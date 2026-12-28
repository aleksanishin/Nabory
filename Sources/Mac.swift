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
        if current == lang { return true }
        for sourceID in lang.sourceIDs {
            let match = [kTISPropertyInputSourceID as String: sourceID] as CFDictionary
            guard let list = TISCreateInputSourceList(match, true)?.takeRetainedValue() as? [TISInputSource],
                  let target = list.first else { continue }
            if TISGetInputSourceProperty(target, kTISPropertyInputSourceIsEnabled) == nil
                || Unmanaged<CFBoolean>.fromOpaque(TISGetInputSourceProperty(target, kTISPropertyInputSourceIsEnabled)!).takeUnretainedValue() != kCFBooleanTrue {
                _ = TISEnableInputSource(target)
            }
            let ok = TISSelectInputSource(target) == noErr
            if ok && sound { Sound.play() }
            if ok { return true }
        }
        return false
    }

    static func toggle() {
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
        (cached ?? NSSound(named: "Pop"))?.play()
    }

    private static let cached = NSSound(data: tick())

    private static func tick() -> Data {
        let rate = 44100
        let count = Int(Double(rate) * 0.11)
        var samples = [Int16](repeating: 0, count: count * 2)
        for n in 0..<count {
            let t = Double(n) / Double(rate)
            let left = voice(t, delay: 0)
            let right = voice(t, delay: 0.00035)
            samples[n * 2] = Int16((max(-1, min(1, left)) * Double(Int16.max)).rounded())
            samples[n * 2 + 1] = Int16((max(-1, min(1, right)) * Double(Int16.max)).rounded())
        }
        let dataSize = samples.count * 2
        var data = Data()
        data.reserveCapacity(44 + dataSize)
        func ascii(_ value: String) { data.append(contentsOf: value.utf8) }
        func u16(_ value: UInt16) {
            var le = value.littleEndian
            data.append(Data(bytes: &le, count: 2))
        }
        func u32(_ value: UInt32) {
            var le = value.littleEndian
            data.append(Data(bytes: &le, count: 4))
        }
        ascii("RIFF")
        u32(UInt32(36 + dataSize))
        ascii("WAVE")
        ascii("fmt ")
        u32(16)
        u16(1)
        u16(2)
        u32(UInt32(rate))
        u32(UInt32(rate * 4))
        u16(4)
        u16(16)
        ascii("data")
        u32(UInt32(dataSize))
        samples.withUnsafeBytes { data.append(contentsOf: $0) }
        return data
    }

    private static func voice(_ time: Double, delay: Double) -> Double {
        click(time - delay, start: 0, amp: 0.36, freq: 2390, decay: 0.009)
            + click(time - delay, start: 0.018, amp: 0.15, freq: 2360, decay: 0.008)
            + click(time - delay, start: 0.033, amp: 0.13, freq: 2430, decay: 0.012)
    }

    private static func click(_ time: Double, start: Double, amp: Double, freq: Double, decay: Double) -> Double {
        let dt = time - start
        guard dt >= 0, dt < 0.05 else { return 0 }
        let attack = min(1, dt / 0.0011)
        let env = attack * exp(-dt / decay)
        let tone = freq * (1 - 0.07 * min(1, dt / 0.03))
        let body = sin(2 * .pi * tone * dt) + 0.26 * sin(4 * .pi * tone * dt)
        var noise = 0.0
        if dt < 0.0035 {
            let bits = (UInt32(dt * 44100) &* 1_103_515_245 &+ 12_345) & 0x7fff
            noise = (Double(bits) / 32768 * 2 - 1) * 0.16 * (1 - dt / 0.0035)
        }
        return amp * env * (body + noise)
    }
}

enum Exclusions {
    private static let always = [
        "com.apple.passwords", "com.apple.keychainaccess", "com.agilebits.", "com.1password.",
        "com.bitwarden.", "org.keepassxc.", "com.apple.loginwindow", "com.apple.securityagent",
        "com.parallels.", "com.microsoft.rdc", "com.apple.screensharing"
    ]
    private static let optional = [
        "com.apple.terminal", "com.googlecode.iterm2", "dev.warp.", "com.mitchellh.ghostty",
        "net.kovidgoyal.kitty", "org.alacritty", "com.github.wez.wezterm", "co.zeit.hyper",
        "com.termius", "org.tabby", "com.panic.prompt", "com.apple.dt.xcode",
        "com.microsoft.vscode", "com.visualstudio.code", "com.todesktop.230313mzl4w4u92",
        "com.google.antigravity", "com.exafunction.windsurf", "com.jetbrains.", "com.sublimetext.",
        "dev.zed.", "org.vim.", "org.gnu.emacs", "com.panic.nova", "com.barebones.bbedit",
        "com.github.atom", "com.google.android.studio", "com.posit.", "org.rstudio."
    ]

    static var allowedIDs: Set<String> {
        get { Set((UserDefaults.standard.stringArray(forKey: "allowedExcludedApps") ?? []).map { $0.lowercased() }) }
        set { UserDefaults.standard.set(Array(newValue).sorted(), forKey: "allowedExcludedApps") }
    }

    static func blocked(_ bundle: String) -> Bool {
        let id = bundle.lowercased()
        if id.isEmpty || matches(id, always) { return true }
        return matches(id, optional) && !allowedIDs.contains(id)
    }

    static func canAllow(_ bundle: String) -> Bool {
        let id = bundle.lowercased()
        return !id.isEmpty && !matches(id, always) && matches(id, optional)
    }

    static func toggleAllowed(_ bundle: String) {
        let id = bundle.lowercased()
        guard canAllow(id) else { return }
        var ids = allowedIDs
        if ids.contains(id) { ids.remove(id) } else { ids.insert(id) }
        allowedIDs = ids
    }

    static func candidates() -> [(id: String, name: String)] {
        var seen = Set<String>()
        var result: [(id: String, name: String)] = []
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            guard let raw = app.bundleIdentifier else { continue }
            let id = raw.lowercased()
            guard canAllow(id), seen.insert(id).inserted else { continue }
            result.append((id, app.localizedName ?? raw))
        }
        for id in allowedIDs where seen.insert(id).inserted {
            let name = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)?
                .deletingPathExtension().lastPathComponent ?? id
            result.append((id, name))
        }
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private static func matches(_ id: String, _ prefixes: [String]) -> Bool {
        prefixes.contains { id.hasPrefix($0) }
    }
}

struct Editor {
    let element: AXUIElement
    static let syntheticEventMarker: Int64 = 0x534D454E41

    static func focused(pid: pid_t) -> Editor? {
        guard !IsSecureEventInputEnabled() else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.12)
        if let editor = readFocused(app) { return editor }
        // Chrome exposes page text only after a full accessibility tree walk.
        wake(app)
        return readFocused(app)
    }

    private static func readFocused(_ app: AXUIElement) -> Editor? {
        var object: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &object) == .success,
              let object, CFGetTypeID(object) == AXUIElementGetTypeID() else { return nil }
        let editor = Editor(element: object as! AXUIElement)
        AXUIElementSetMessagingTimeout(editor.element, 0.12)
        guard editor.safe else { return nil }
        return editor
    }

    private static func wake(_ app: AXUIElement) {
        AXUIElementSetMessagingTimeout(app, 0.5)
        _ = AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        walk(app, depth: 0)
    }

    private static func walk(_ element: AXUIElement, depth: Int) {
        guard depth < 25 else { return }
        AXUIElementSetMessagingTimeout(element, 0.5)
        var names: CFArray?
        if AXUIElementCopyAttributeNames(element, &names) == .success, let list = names as? [String] {
            for name in list {
                var value: CFTypeRef?
                _ = AXUIElementCopyAttributeValue(element, name as CFString, &value)
            }
        }
        var children: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &children) == .success,
              let list = children as? [AXUIElement] else { return }
        for child in list.prefix(40) {
            walk(child, depth: depth + 1)
        }
    }

    func read(_ key: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else { return nil }
        return value
    }

    var safe: Bool {
        guard !IsSecureEventInputEnabled(),
              let role = read(kAXRoleAttribute) as? String,
              ["AXTextField", "AXTextArea", "AXComboBox"].contains(role) else { return false }
        let subrole = read(kAXSubroleAttribute) as? String ?? ""
        return !subrole.localizedCaseInsensitiveContains("secure") && !subrole.localizedCaseInsensitiveContains("password")
    }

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
        guard start >= 0, (1...4000).contains(length) else { return nil }
        var r = CFRange(location: start, length: length)
        guard let value = AXValueCreate(.cfRange, &r) else { return nil }
        var result: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(element, kAXStringForRangeParameterizedAttribute as CFString,
                                                        value, &result) == .success,
              let text = result as? String, text.utf16.count == length else { return nil }
        return text
    }

    var selection: (start: Int, length: Int, text: String)? {
        guard let range, range.length > 0, range.length <= 4000 else { return nil }
        let selected = read(kAXSelectedTextAttribute) as? String
        let value = (selected?.utf16.count == range.length ? selected : nil) ?? text(range.location, range.length)
        guard let value, value.utf16.count == range.length else { return nil }
        return (range.location, range.length, value)
    }

    func select(_ start: Int, _ length: Int) -> Bool {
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
        guard selection?.text == original || self.text(start, original.utf16.count) == original else { return false }
        _ = select(start, original.utf16.count)
        _ = insert(text)
        if waitForSelection(text, start: start) {
            _ = select(start, text.utf16.count)
            return true
        }
        guard self.text(start, original.utf16.count) == original else { return false }
        _ = select(start, original.utf16.count)
        _ = postKey(51)
        _ = insert(text)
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
    func replace(_ change: Replacement, at end: Int) -> Bool {
        let size = change.original.utf16.count
        let start = end - size
        guard size == change.text.utf16.count, size > 0, start >= 0,
              safe, caret == end, string(start, size) == change.original else { return false }
        if replaceByAccessibility(change, start: start, size: size, end: end) {
            _ = select(start + change.text.utf16.count, 0)
            return true
        }
        if caret != end { _ = select(end, 0) }
        guard caret == end, string(start, size) == change.original else { return false }
        guard replaceBySelection(change, start: start, size: size, end: end) else { return false }
        _ = select(start + change.text.utf16.count, 0)
        return true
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
        _ = insert(change.text)
        if waitUntil(change.text, start: start, size: size) { return true }
        // Safari can keep the caret in place and ignore a Unicode replacement of the selection.
        guard caret == end || range?.location == start, string(start, size) == change.original,
              selectOriginal(change.original, start: start, size: size) else {
            _ = select(end, 0)
            return false
        }
        _ = postKey(51)
        _ = insert(change.text)
        if waitUntil(change.text, start: start, size: size) { return true }
        _ = select(end, 0)
        return false
    }

    private func selectOriginal(_ original: String, start: Int, size: Int) -> Bool {
        guard select(start, size) else { return false }
        for _ in 0..<8 {
            if let selected = range, selected.location == start, selected.length == size,
               (read(kAXSelectedTextAttribute) as? String ?? string(start, size)) == original {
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

    private func insert(_ text: String) -> Bool {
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
