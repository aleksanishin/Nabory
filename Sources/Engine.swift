import AppKit
import Carbon

private func keyboardCallback(proxy: CGEventTapProxy, type: CGEventType,
                              event: CGEvent, context: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    if let context {
        let engine = Unmanaged<Engine>.fromOpaque(context).takeUnretainedValue()
        if engine.handle(type, event) { return nil }
    }
    return Unmanaged.passUnretained(event)
}

final class Engine {
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var layoutTap = ModifierTap()
    private var undoTap = ModifierTap()
    private var replaceTap = ModifierTap()
    private var doubleShift = DoubleShift()
    private var leftShift = false
    private var rightShift = false
    private var bothShifts = false
    private var lastCaps: TimeInterval = 0
    private var capturedChord: Int64?
    private var pid: pid_t = -1
    private var length = 0
    private var pending: DispatchWorkItem?
    private var expire: DispatchWorkItem?
    private var undo: (editor: Editor, change: Replacement, previous: Language, start: Int)?
    private var skipWord = false
    private var capturedSpace = false
    private var undoFresh = false
    private var undoAutomatic = false
    private var pendingException: String?
    private var rejectFresh = false
    private var replacing = false
    private var held: [(CGKeyCode, CGEventFlags)] = []

    var manual = UserDefaults.standard.bool(forKey: "manualOnly") {
        didSet {
            UserDefaults.standard.set(manual, forKey: "manualOnly")
            reset()
        }
    }

    var paused = false
    var onPauseToggle: (() -> Void)?

    var active: Bool {
        guard let tap else { return false }
        return CFMachPortIsValid(tap) && CGEvent.tapIsEnabled(tap: tap)
    }

    private let converter = Converter { word, language in
        let checker = NSSpellChecker.shared
        let range = checker.checkSpelling(of: word, startingAt: 0, language: language.spelling,
                                          wrap: false, inSpellDocumentWithTag: 0, wordCount: nil)
        return range.length == 0
    }

    func start() {
        guard !active, AXIsProcessTrusted() else { return }
        stop()
        let events: [CGEventType] = [.keyDown, .keyUp, .flagsChanged, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        let mask = events.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .tailAppendEventTap,
                    options: .defaultTap, eventsOfInterest: mask, callback: keyboardCallback,
                    userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
        tap = port
        source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
    }

    func stop() {
        reset()
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        source = nil
        tap = nil
    }

    func reset() {
        pending?.cancel()
        expire?.cancel()
        undo = nil
        undoFresh = false
        undoAutomatic = false
        pendingException = nil
        rejectFresh = false
        length = 0
        skipWord = false
        held.removeAll()
        layoutTap.cancel()
        undoTap.cancel()
        replaceTap.cancel()
        doubleShift.cancel()
    }

    private func allowed() -> Bool {
        guard !IsSecureEventInputEnabled(),
              let app = NSWorkspace.shared.frontmostApplication,
              !Exclusions.blocked(app.bundleIdentifier ?? "") else { reset(); return false }
        if pid != app.processIdentifier {
            reset()
            pid = app.processIdentifier
        }
        return true
    }

    // Only count physical keys. Get the actual word from an editable, nonsecure field.
    func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            reset()
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        }
        guard type == .flagsChanged || type == .keyDown || type == .keyUp else { reset(); return false }
        if event.getIntegerValueField(.eventSourceUserData) == Editor.syntheticEventMarker { return false }
        let key = event.getIntegerValueField(.keyboardEventKeycode)
        if replacing {
            if type == .keyDown { held.append((CGKeyCode(key), event.flags)) }
            return type == .keyDown || type == .keyUp
        }
        if type == .keyUp {
            if capturedSpace && Hotkeys.replace.keyCode == key { capturedSpace = false; return true }
            if capturedChord == key { capturedChord = nil; return true }
            return false
        }
        let flags = event.flags
        if Hotkeys.recording { return false }
        if type == .flagsChanged {
            return handleTap(key: key, flags: flags)
        }
        layoutTap.cancel()
        undoTap.cancel()
        replaceTap.cancel()
        doubleShift.cancel()
        let mods = flags.intersection([.maskCommand, .maskControl, .maskAlternate, .maskShift, .maskSecondaryFn])
        if Hotkeys.replace.matchesChord(key: key, flags: flags), allowed() {
            if !capturedSpace {
                capturedSpace = true
                pending?.cancel()
                DispatchQueue.main.async { [weak self] in self?.replaceByHand() }
            }
            return true
        }
        if Hotkeys.layout.matchesChord(key: key, flags: flags), allowed() {
            if capturedChord != key {
                capturedChord = key
                DispatchQueue.main.async { [weak self] in self?.switchLayoutOrReject() }
            }
            return true
        }
        if Hotkeys.undo.matchesChord(key: key, flags: flags), Hotkeys.undo != Hotkeys.layout, !manual, allowed() {
            if capturedChord != key {
                capturedChord = key
                DispatchQueue.main.async { [weak self] in self?.revert() }
            }
            return true
        }
        rejectFresh = false
        pendingException = nil
        guard !manual, !paused else { return false }
        undoFresh = false
        guard mods.subtracting(.maskShift).isEmpty, key <= 50, key != 36, key != 48, allowed() else {
            reset()
            return false
        }
        pending?.cancel()
        let space = key == 49
        let finish = space || key == 43 || key == 47 || key == 41 ||
            (flags.contains(.maskShift) && [18,22,26,44].contains(key))
        let count = length + 1
        length = space ? 0 : min(49, count)
        defer { if space { skipWord = false } }
        guard !skipWord, count <= 44, count >= 4 || (finish && count >= 3) else { return false }
        let task = DispatchWorkItem { [weak self] in self?.check(limit: count, finished: finish) }
        pending = task
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(24), execute: task)
        return false
    }

    private func replaceByHand() {
        if convertSelection() { return }
        check(limit: 48, finished: true, explicit: true)
    }

    @discardableResult
    private func convertSelection() -> Bool {
        let owner = pid
        guard allowed(), owner == pid, let current = Layout.current,
              let editor = Editor.focused(pid: pid), let selected = editor.selection,
              selected.text.contains(where: \.isLetter),
              let change = converter.convertSelection(selected.text, current: current),
              Layout.current == current, NSWorkspace.shared.frontmostApplication?.processIdentifier == owner,
              let stillFocused = Editor.focused(pid: owner), CFEqual(stillFocused.element, editor.element) else { return false }
        if change.target != current {
            guard Layout.select(change.target, sound: false) else { return false }
        }
        replacing = true
        let replaced = editor.replaceSelection(selected.text, with: change.text)
        guard replaced else {
            replacing = false
            if change.target != current { _ = Layout.select(current, sound: false) }
            drainHeld()
            return false
        }
        if change.target != current { Sound.play() }
        Diagnostics.note("selection", length: change.original.count)
        skipWord = true
        length = 0
        drainHeld()
        replacing = false
        drainHeld()
        return true
    }

    private func check(limit: Int, finished: Bool, explicit: Bool = false) {
        let owner = pid
        guard allowed(), owner == pid, explicit || (!manual && !paused),
              let current = Layout.current, let editor = Editor.focused(pid: pid),
              let end = editor.caret, end > 0 else { return }
        let start = max(0, end - min(limit + 1, 48))
        guard let before = editor.string(start, end - start),
              let change = converter.correction(before: before, complete: start == 0, source: current,
                                                manual: explicit, finished: finished),
              change.original.utf16.count <= limit,
              Layout.current == current, NSWorkspace.shared.frontmostApplication?.processIdentifier == owner,
              let stillFocused = Editor.focused(pid: owner), CFEqual(stillFocused.element, editor.element) else { return }
        // Switch first so the rest of the word is typed in the new layout
        // while Safari and similar apps finish the replacement.
        let layoutChanged = change.target != current
        if layoutChanged {
            guard Layout.select(change.target, sound: false) else { return }
        }
        replacing = true
        let replaced = editor.replace(change, at: end)
        guard replaced else {
            replacing = false
            if layoutChanged { _ = Layout.select(current, sound: false) }
            drainHeld()
            return
        }
        if layoutChanged { Sound.play() }
        Diagnostics.note(explicit ? "manual" : layoutChanged ? "layout" : "spelling", length: change.original.count)
        if explicit { CorrectionMemory.accept(change) }
        if !manual {
            undo = (editor, change, current, end - change.text.utf16.count)
            undoFresh = true
            undoAutomatic = !explicit && layoutChanged
            expire?.cancel()
            let accepted = change
            let timeout = DispatchWorkItem { [weak self] in
                CorrectionMemory.accept(accepted)
                self?.undo = nil
                self?.undoFresh = false
                self?.undoAutomatic = false
            }
            expire = timeout
            DispatchQueue.main.asyncAfter(deadline: .now() + 30, execute: timeout)
        }
        skipWord = change.text.last?.isWhitespace != true
        length = 0
        drainHeld()
        replacing = false
        drainHeld()
    }

    private func switchLayoutOrReject() {
        if !manual, rejectFresh, let word = pendingException {
            WordExceptions.remember(word)
            pendingException = nil
            rejectFresh = false
            expire?.cancel()
            Diagnostics.note("exception", length: word.count)
            return
        }
        if !manual, undoFresh, undoAutomatic, revert() { return }
        Layout.toggle()
    }

    @discardableResult
    private func revert() -> Bool {
        guard let last = undo, Layout.current == last.change.target,
              let editor = Editor.focused(pid: pid), CFEqual(editor.element, last.editor.element),
              let end = editor.caret, let current = editor.string(last.start, end - last.start),
              let back = last.change.reversed(in: current, previous: last.previous) else { return false }
        replacing = true
        let replaced = editor.replace(back, at: end)
        guard replaced else {
            replacing = false
            drainHeld()
            return false
        }
        let replay = held
        let word = back.text
        reset()
        held = replay
        skipWord = !current.hasSuffix(" ")
        pendingException = word
        rejectFresh = true
        CorrectionMemory.forget(word)
        Diagnostics.note("undo", length: word.count)
        let timeout = DispatchWorkItem { [weak self] in
            self?.pendingException = nil
            self?.rejectFresh = false
        }
        expire = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 30, execute: timeout)
        if !Layout.select(back.target) { NSSound.beep() }
        drainHeld()
        replacing = false
        drainHeld()
        return true
    }

    private func drainHeld() {
        for _ in 0..<10 {
            if held.isEmpty {
                pause()
                if held.isEmpty { return }
            }
            let sawSpace = held.contains { $0.0 == 49 }
            replayHeld()
            if sawSpace { skipWord = false }
            pause()
        }
        replayHeld()
    }

    private func pause() {
        RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.02))
    }

    private func replayHeld() {
        let keys = held
        held.removeAll()
        let source = CGEventSource(stateID: .hidSystemState)
        for (key, flags) in keys {
            guard let down = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: true),
                  let up = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: false) else { continue }
            down.flags = flags
            up.flags = flags
            down.setIntegerValueField(.eventSourceUserData, value: Editor.syntheticEventMarker)
            up.setIntegerValueField(.eventSourceUserData, value: Editor.syntheticEventMarker)
            down.post(tap: .cghidEventTap)
            up.post(tap: .cghidEventTap)
            pause()
        }
    }

    private func handleTap(key: Int64, flags: CGEventFlags) -> Bool {
        let now = ProcessInfo.processInfo.systemUptime
        if key == 56 || key == 60 {
            let raw = flags.rawValue
            leftShift = (raw & 0x00000002) != 0
            rightShift = (raw & 0x00000004) != 0
            let down = key == 56 ? leftShift : rightShift
            let both = leftShift && rightShift
            if down {
                rejectFresh = false
                pendingException = nil
            }
            if both && !bothShifts {
                bothShifts = true
                doubleShift.cancel()
                DispatchQueue.main.async { [weak self] in self?.onPauseToggle?() }
                return false
            }
            if !both { bothShifts = false }
            let others: CGEventFlags = [.maskAlternate, .maskCommand, .maskControl, .maskSecondaryFn]
            let alone = flags.intersection(others).isEmpty
            if Hotkeys.replace.doubleTap, doubleShift.update(down: down, alone: alone, both: both, time: now) {
                pending?.cancel()
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.allowed() else { return }
                    self.replaceByHand()
                }
            }
            return false
        }
        if Hotkeys.layout.tap == .caps, key == 57 {
            layoutTap.cancel()
            undoTap.cancel()
            if now - lastCaps > 0.35, allowed() {
                lastCaps = now
                DispatchQueue.main.async { [weak self] in self?.switchLayoutOrReject() }
            }
            return true
        }
        if Hotkeys.undo.tap == .caps, Hotkeys.layout.tap != .caps, key == 57, !manual {
            if now - lastCaps > 0.35, allowed() {
                lastCaps = now
                DispatchQueue.main.async { [weak self] in self?.revert() }
            }
            return true
        }

        let layoutKey = Hotkeys.layout.tap
        let undoKey = Hotkeys.undo.tap
        let replaceKey = Hotkeys.replace.tap
        guard [layoutKey, undoKey, replaceKey].contains(where: { $0?.keyCodes.contains(key) == true }) else {
            layoutTap.cancel()
            undoTap.cancel()
            replaceTap.cancel()
            return false
        }

        func alone(_ tap: TapKey) -> Bool {
            var others: CGEventFlags = [.maskShift, .maskAlternate, .maskCommand, .maskControl, .maskSecondaryFn]
            if let mine = tap.flag { others.remove(mine) }
            return flags.intersection(others).isEmpty
        }

        var fired = false
        if let layoutKey, layoutKey.keyCodes.contains(key), let flag = layoutKey.flag {
            fired = layoutTap.update(down: flags.contains(flag), alone: alone(layoutKey), time: now) || fired
        }
        if let undoKey, undoKey.keyCodes.contains(key), let flag = undoKey.flag {
            fired = undoTap.update(down: flags.contains(flag), alone: alone(undoKey), time: now) || fired
        }
        if let replaceKey, replaceKey.keyCodes.contains(key), let flag = replaceKey.flag {
            fired = replaceTap.update(down: flags.contains(flag), alone: alone(replaceKey), time: now) || fired
        }
        guard fired else { return false }
        DispatchQueue.main.async { [weak self] in
            guard let self, self.allowed() else { return }
            if Hotkeys.replace.tap?.keyCodes.contains(key) == true {
                self.replaceByHand()
            } else if Hotkeys.layout.tap?.keyCodes.contains(key) == true {
                self.switchLayoutOrReject()
            } else if !self.manual {
                self.revert()
            }
        }
        return false
    }
}
