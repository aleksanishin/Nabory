import AppKit
import Carbon

enum Layout {
    static func id(_ input: TISInputSource) -> String? {
        guard let raw = TISGetInputSourceProperty(input, kTISPropertyInputSourceID) else { return nil }
        return Unmanaged<CFString>.fromOpaque(raw).takeUnretainedValue() as String
    }

    static var current: Language? {
        guard let input = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return nil }
        let currentID = id(input)
        return Language.allCases.first { $0.sourceIDs.contains(currentID ?? "") }
    }

    @discardableResult
    static func select(_ lang: Language, sound: Bool = true) -> Bool {
        guard !IsSecureEventInputEnabled() else { return false }
        if current == lang { return true }
        for sourceID in lang.sourceIDs {
            let match = [kTISPropertyInputSourceID as String: sourceID] as CFDictionary
            guard let list = TISCreateInputSourceList(match, true)?.takeRetainedValue() as? [TISInputSource],
                  let target = list.first else { continue }
            if TISGetInputSourceProperty(target, kTISPropertyInputSourceIsEnabled) == nil
                || Unmanaged<CFBoolean>.fromOpaque(TISGetInputSourceProperty(target, kTISPropertyInputSourceIsEnabled)!).takeUnretainedValue() != kCFBooleanTrue {
                _ = TISEnableInputSource(target)
            }
            // A newly enabled source may not be ready until the next attempt.
            if TISSelectInputSource(target) != noErr {
                guard !IsSecureEventInputEnabled(), TISSelectInputSource(target) == noErr else { continue }
            }
            if sound { Sound.play() }
            return true
        }
        return false
    }

    static func toggle() {
        guard !IsSecureEventInputEnabled() else { return }
        guard let lang = current else { NSSound.beep(); return }
        var next = lang.next
        for _ in 0..<Language.allCases.count {
            if select(next) { return }
            next = next.next
        }
        NSSound.beep()
    }
}

enum Sound {
    static var enabled: Bool {
        get { UserDefaults.standard.object(forKey: "playSound") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "playSound") }
    }

    static func play() {
        guard enabled else { return }
        guard let sound = cached else { return }
        if sound.isPlaying { sound.stop() }
        sound.play()
    }

    private static let cached = Bundle.main.url(forResource: "Nabory", withExtension: "wav")
        .flatMap { NSSound(contentsOf: $0, byReference: false) }
}

enum Exclusions {
    // Credentials and system authentication are never user-configurable.
    private static let protectedIDs = [
        "com.apple.passwords", "com.apple.keychainaccess", "com.agilebits", "com.1password",
        "com.bitwarden", "org.keepassxc", "com.apple.loginwindow", "com.apple.securityagent",
        "com.apple.authorizationhost"
    ]

    // The old allow list only overrode defaults. Its entries must stay enabled.
    static var disabledIDs: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: "disabledApps") ?? []) }
        set { UserDefaults.standard.set(newValue.sorted(), forKey: "disabledApps") }
    }

    static var manualIDs: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: "manualApps") ?? []) }
        set { UserDefaults.standard.set(newValue.sorted(), forKey: "manualApps") }
    }

    static func canConfigure(_ bundle: String) -> Bool {
        let id = bundle.lowercased()
        return !id.isEmpty && !protectedIDs.contains { id == $0 || id.hasPrefix($0 + ".") }
    }

    static func blocked(_ bundle: String) -> Bool {
        !canConfigure(bundle) || disabledIDs.contains(bundle.lowercased())
    }

    static func setDisabled(_ disabled: Bool, for bundle: String) {
        guard canConfigure(bundle) else { return }
        let id = bundle.lowercased()
        if disabled {
            manualIDs.remove(id)
            disabledIDs.insert(id)
        } else { disabledIDs.remove(id) }
    }

    static func setManual(_ manual: Bool, for bundle: String) {
        guard canConfigure(bundle) else { return }
        let id = bundle.lowercased()
        if manual {
            disabledIDs.remove(id)
            manualIDs.insert(id)
        } else { manualIDs.remove(id) }
    }

    static func candidates(prioritizing chosen: Set<String> = disabledIDs) -> [(id: String, name: String)] {
        var names: [String: String] = [:]
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            guard let raw = app.bundleIdentifier, canConfigure(raw) else { continue }
            names[raw.lowercased()] = app.localizedName ?? raw
        }
        for id in disabledIDs.union(manualIDs) where names[id] == nil && canConfigure(id) {
            names[id] = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)?
                .deletingPathExtension().lastPathComponent ?? id
        }
        return names.map { (id: $0.key, name: $0.value) }.sorted {
            if chosen.contains($0.id) != chosen.contains($1.id) { return chosen.contains($0.id) }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }
}

struct Editor {
    let element: AXUIElement
    static let syntheticEventMarker: Int64 = 0x534D454E41

    static func focused(pid: pid_t) -> Editor? {
        guard !IsSecureEventInputEnabled() else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.12)
        if let field = readFocused(app) {
            if field.isProtected { return nil }
            if field.isEditor { return field }
        }
        // Some web and cross-platform controls expose focus only after AX is enabled.
        // Never fetch values from unrelated controls in the window.
        _ = AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        guard let field = readFocused(app), !field.isProtected else { return nil }
        if field.isEditor { return field }
        // A window alone is not a focused editor. Do not walk a whole chat or
        // document tree looking for a child to edit.
        if field.read(kAXRoleAttribute) as? String == kAXWindowRole { return nil }
        // A composite control can report focus on the container instead of its editor.
        // Only accept a child that reports keyboard focus itself.
        var budget = 32
        return field.focusedChild(depth: 4, budget: &budget)
    }

    private func focusedChild(depth: Int, budget: inout Int) -> Editor? {
        guard depth > 0, budget > 0 else { return nil }
        var objects: CFArray?
        guard AXUIElementCopyAttributeValues(element, kAXChildrenAttribute as CFString, 0, budget,
                                             &objects) == .success,
              let children = objects as? [AXUIElement] else { return nil }
        for child in children {
            guard budget > 0 else { break }
            budget -= 1
            let candidate = Editor(element: child)
            if candidate.read(kAXFocusedAttribute) as? Bool == true, candidate.safe { return candidate }
            if let role = candidate.read(kAXRoleAttribute) as? String,
               ["AXGroup", "AXScrollArea", "AXWebArea", "AXSplitGroup"].contains(role),
               let nested = candidate.focusedChild(depth: depth - 1, budget: &budget) { return nested }
        }
        return nil
    }

    private static func readFocused(_ app: AXUIElement) -> Editor? {
        var object: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &object) == .success,
              let object, CFGetTypeID(object) == AXUIElementGetTypeID() else { return nil }
        let editor = Editor(element: object as! AXUIElement)
        AXUIElementSetMessagingTimeout(editor.element, 0.12)
        return editor
    }

    static func protectedFocus(pid: pid_t) -> Bool {
        if IsSecureEventInputEnabled() { return true }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.08)
        return readFocused(app)?.isProtected == true
    }

    func read(_ key: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else { return nil }
        return value
    }

    private var isProtected: Bool {
        if IsSecureEventInputEnabled() { return true }
        let subrole = read(kAXSubroleAttribute) as? String ?? ""
        if subrole.localizedCaseInsensitiveContains("secure") ||
           subrole.localizedCaseInsensitiveContains("password") { return true }
        return read("AXProtectedContent") as? Bool == true
    }

    private var isEditor: Bool {
        guard let role = read(kAXRoleAttribute) as? String else { return false }
        if ["AXTextField", "AXTextArea", "AXComboBox"].contains(role) { return true }
        // Accept a custom editor only when it explicitly advertises editable text.
        return read("AXEditable") as? Bool == true && range != nil
    }

    var safe: Bool { !isProtected && isEditor }

    var range: CFRange? {
        guard let value = read(kAXSelectedTextRangeAttribute),
              CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var result = CFRange()
        guard AXValueGetValue(value as! AXValue, .cfRange, &result), result.location >= 0 else { return nil }
        return result
    }

    var caret: Int? {
        guard let range, range.length == 0 else { return nil }
        return range.location
    }

    func string(_ start: Int, _ length: Int) -> String? {
        guard (1...48).contains(length) else { return nil }
        return text(start, length)
    }

    func text(_ start: Int, _ length: Int) -> String? {
        guard start >= 0, (1...4000).contains(length), safe else { return nil }
        var r = CFRange(location: start, length: length)
        guard let value = AXValueCreate(.cfRange, &r) else { return nil }
        var result: CFTypeRef?
        if AXUIElementCopyParameterizedAttributeValue(element, kAXStringForRangeParameterizedAttribute as CFString,
                                                       value, &result) == .success,
           let text = result as? String, text.utf16.count == length { return text }
        if AXUIElementCopyParameterizedAttributeValue(element, kAXAttributedStringForRangeParameterizedAttribute as CFString,
                                                       value, &result) == .success,
           let text = result as? NSAttributedString, text.length == length { return text.string }
        // A few editors expose a caret and a plain value but no range provider.
        // Bound this fallback to short fields and never write back the whole value.
        guard start <= 4000 - length else { return nil }
        if let count = read(kAXNumberOfCharactersAttribute) as? Int, count > 4000 { return nil }
        guard let raw = read(kAXValueAttribute) as? String else { return nil }
        return Self.substring(raw, start: start, length: length)
    }

    static func substring(_ value: String, start: Int, length: Int) -> String? {
        guard start >= 0, (1...4000).contains(length), start <= 4000 - length,
              value.utf16.count <= 4000, start + length <= value.utf16.count else { return nil }
        let units = value.utf16
        let lower = units.index(units.startIndex, offsetBy: start)
        let upper = units.index(lower, offsetBy: length)
        return String(units[lower..<upper])
    }

    var selection: (start: Int, length: Int, text: String)? {
        guard safe, let range, range.length > 0, range.length <= 4000 else { return nil }
        let selected = read(kAXSelectedTextAttribute) as? String
        let value = (selected?.utf16.count == range.length ? selected : nil) ?? text(range.location, range.length)
        guard let value, value.utf16.count == range.length else { return nil }
        return (range.location, range.length, value)
    }

    func select(_ start: Int, _ length: Int) -> Bool {
        guard safe else { return false }
        var r = CFRange(location: start, length: length)
        guard let value = AXValueCreate(.cfRange, &r) else { return false }
        return AXUIElementSetAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, value) == .success
    }

    func replaceSelection(_ original: String, with text: String) -> Bool {
        guard safe, let current = selection, current.text == original, !text.isEmpty else { return false }
        let start = current.start
        var writable: DarwinBoolean = false
        if AXUIElementIsAttributeSettable(element, kAXSelectedTextAttribute as CFString, &writable) == .success,
           writable.boolValue,
           AXUIElementSetAttributeValue(element, kAXSelectedTextAttribute as CFString, text as CFString) == .success,
           waitForSelection(text, start: start) {
            _ = select(start, text.utf16.count)
            return true
        }
        guard let selected = selection, selected.start == start, selected.text == original,
              insert(text) else { return false }
        if waitForSelection(text, start: start) {
            _ = select(start, text.utf16.count)
            return true
        }
        guard let remaining = selection, remaining.start == start, remaining.text == original,
              postKey(51), insert(text) else { return false }
        if waitForSelection(text, start: start) {
            _ = select(start, text.utf16.count)
            return true
        }
        return false
    }

    private func waitForSelection(_ text: String, start: Int) -> Bool {
        for _ in 0..<10 {
            if self.text(start, text.utf16.count) == text { return true }
            pause()
        }
        return self.text(start, text.utf16.count) == text
    }

    // Automatic correction still refuses a selection made by the user.
    // Some apps report a successful AX write and leave the text unchanged.
    func replace(_ change: Replacement, at end: Int, allowSelectionFallback: Bool = true) -> Bool {
        let size = change.original.utf16.count
        let start = end - size
        guard size == change.text.utf16.count, size > 0, start >= 0,
              safe, caret == end, string(start, size) == change.original else { return false }
        // Keep unchanged letters, spaces and their formatting in place. Validate the
        // full word first, and keep the original caret as the undo boundary.
        let edit = Self.changedRange(change)
        if replaceByAccessibility(edit.change, start: start + edit.offset,
                                  size: edit.change.original.utf16.count, end: end) {
            _ = select(end, 0)
            return true
        }
        if caret != end { _ = select(end, 0) }
        guard allowSelectionFallback, caret == end, string(start, size) == change.original else { return false }
        guard replaceBySelection(change, start: start, size: size, end: end) else { return false }
        _ = select(start + change.text.utf16.count, 0)
        return true
    }

    static func changedRange(_ change: Replacement) -> (offset: Int, change: Replacement) {
        var old = change.original[...], new = change.text[...]
        var offset = 0
        while let first = old.first, first == new.first,
              first.utf16.count == new.first?.utf16.count {
            offset += first.utf16.count
            old.removeFirst()
            new.removeFirst()
        }
        while let last = old.last, last == new.last,
              last.utf16.count == new.last?.utf16.count {
            old.removeLast()
            new.removeLast()
        }
        guard !old.isEmpty, !new.isEmpty, old.utf16.count == new.utf16.count else { return (0, change) }
        return (offset, Replacement(original: String(old), text: String(new), target: change.target))
    }

    private func replaceByAccessibility(_ change: Replacement, start: Int, size: Int, end: Int) -> Bool {
        var writable: DarwinBoolean = false
        guard AXUIElementIsAttributeSettable(element, kAXSelectedTextAttribute as CFString, &writable) == .success,
              writable.boolValue, select(start, size) else { return false }
        func stillSelected() -> Bool {
            guard let r = range else { return false }
            return r.location == start && r.length == size
        }
        guard stillSelected(), read(kAXSelectedTextAttribute) as? String == change.original,
              AXUIElementSetAttributeValue(element, kAXSelectedTextAttribute as CFString,
                                           change.text as CFString) == .success else {
            if stillSelected() { _ = select(end, 0) }
            return false
        }
        if stillSelected() { _ = select(end, 0) }
        return waitUntil(change.text, start: start, size: size)
    }

    private func replaceBySelection(_ change: Replacement, start: Int, size: Int, end: Int) -> Bool {
        guard selectOriginal(change.original, start: start, size: size) else { return false }
        guard insert(change.text) else { return false }
        if waitUntil(change.text, start: start, size: size) { return true }
        // Safari can keep the caret in place and ignore a Unicode replacement of the selection.
        guard caret == end || range?.location == start, string(start, size) == change.original,
              selectOriginal(change.original, start: start, size: size) else {
            _ = select(end, 0)
            return false
        }
        guard postKey(51), insert(change.text) else { return false }
        if waitUntil(change.text, start: start, size: size) { return true }
        _ = select(end, 0)
        return false
    }

    private func selectOriginal(_ original: String, start: Int, size: Int) -> Bool {
        guard select(start, size) else { return false }
        for _ in 0..<8 {
            if let selected = selection, selected.start == start, selected.length == size, selected.text == original {
                return true
            }
            pause()
        }
        return false
    }

    private func waitUntil(_ text: String, start: Int, size: Int) -> Bool {
        for _ in 0..<10 {
            if string(start, size) == text { return true }
            pause()
        }
        return string(start, size) == text
    }

    private func pause() {
        RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.015))
    }

    private var stillFocused: Bool {
        var pid: pid_t = 0
        guard AXUIElementGetPid(element, &pid) == .success,
              let app = NSWorkspace.shared.frontmostApplication, app.processIdentifier == pid,
              !Exclusions.blocked(app.bundleIdentifier ?? ""),
              let current = Self.focused(pid: pid) else { return false }
        return CFEqual(current.element, element)
    }

    private func insert(_ text: String) -> Bool {
        guard stillFocused else { return false }
        let source = CGEventSource(stateID: .hidSystemState)
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false) else { return false }
        var chars = Array(text.utf16)
        down.keyboardSetUnicodeString(stringLength: chars.count, unicodeString: &chars)
        up.keyboardSetUnicodeString(stringLength: chars.count, unicodeString: &chars)
        stamp(down)
        stamp(up)
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
        return true
    }

    private func postKey(_ code: CGKeyCode) -> Bool {
        guard stillFocused else { return false }
        let source = CGEventSource(stateID: .hidSystemState)
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: false) else { return false }
        stamp(down)
        stamp(up)
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
        return true
    }

    private func stamp(_ event: CGEvent) {
        event.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventMarker)
    }
}
