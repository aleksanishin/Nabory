import AppKit

enum TapKey: String {
    case control, option, command, caps

    var keyCodes: Set<Int64> {
        switch self {
        case .control: return [59, 62]
        case .option: return [58, 61]
        case .command: return [54, 55]
        case .caps: return [57]
        }
    }

    var flag: CGEventFlags? {
        switch self {
        case .control: return .maskControl
        case .option: return .maskAlternate
        case .command: return .maskCommand
        case .caps: return nil
        }
    }
}

struct Hotkey: Equatable {
    var tap: TapKey?
    var keyCode: Int64?
    var control = false
    var option = false
    var command = false
    var shift = false

    var doubleTap = false

    static let layoutDefault = Hotkey(tap: .control)
    static let undoDefault = Hotkey(tap: .control)
    static let replaceDefault = Hotkey(doubleTap: true)
    static let legacyReplace = Hotkey(keyCode: 49, control: true, option: true)

    var isTap: Bool { tap != nil }

    var display: String {
        if doubleTap { return "Double Shift" }
        if let tap {
            switch tap {
            case .control: return "Control"
            case .option: return "Option"
            case .command: return "Command"
            case .caps: return "Caps Lock"
            }
        }
        var parts: [String] = []
        if control { parts.append("Control") }
        if option { parts.append("Option") }
        if shift { parts.append("Shift") }
        if command { parts.append("Command") }
        parts.append(Self.keyName(keyCode ?? -1))
        return parts.joined(separator: "-")
    }

    var stored: String {
        if doubleTap { return "double:shift" }
        if let tap { return "tap:\(tap.rawValue)" }
        return "chord:\(keyCode ?? -1):\(control ? 1 : 0)\(option ? 1 : 0)\(command ? 1 : 0)\(shift ? 1 : 0)"
    }

    static func parse(_ raw: String?) -> Hotkey? {
        guard let raw, !raw.isEmpty else { return nil }
        if raw == "double:shift" { return Hotkey(doubleTap: true) }
        if raw.hasPrefix("tap:"), let tap = TapKey(rawValue: String(raw.dropFirst(4))) {
            return Hotkey(tap: tap)
        }
        let parts = raw.split(separator: ":")
        guard parts.count == 3, parts[0] == "chord", let code = Int64(parts[1]), parts[2].count == 4 else { return nil }
        let flags = Array(parts[2])
        return Hotkey(keyCode: code, control: flags[0] == "1", option: flags[1] == "1", command: flags[2] == "1", shift: flags[3] == "1")
    }

    func matchesChord(key: Int64, flags: CGEventFlags) -> Bool {
        guard tap == nil, keyCode == key else { return false }
        let mods = flags.intersection([.maskCommand, .maskControl, .maskAlternate, .maskShift])
        return mods.contains(.maskControl) == control
            && mods.contains(.maskAlternate) == option
            && mods.contains(.maskCommand) == command
            && mods.contains(.maskShift) == shift
    }

    static func chord(key: Int64, flags: CGEventFlags) -> Hotkey? {
        let mods = flags.intersection([.maskCommand, .maskControl, .maskAlternate, .maskShift])
        guard !mods.isEmpty else { return nil }
        return Hotkey(keyCode: key,
                      control: mods.contains(.maskControl),
                      option: mods.contains(.maskAlternate),
                      command: mods.contains(.maskCommand),
                      shift: mods.contains(.maskShift))
    }

    static func reserved(_ hotkey: Hotkey) -> Bool {
        guard hotkey.tap == nil, let key = hotkey.keyCode else { return false }
        if key == 49 && hotkey.command && !hotkey.control && !hotkey.option { return true }
        if key == 49 && hotkey.control && !hotkey.command && !hotkey.option && !hotkey.shift { return true }
        if key == 48 && hotkey.command { return true }
        return false
    }

    private static func keyName(_ code: Int64) -> String {
        switch code {
        case 49: return "Space"
        case 36: return "Return"
        case 48: return "Tab"
        case 51: return "Delete"
        case 53: return "Escape"
        default:
            let letters: [Int64: String] = [
                0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V",
                11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T", 31: "O", 32: "U",
                34: "I", 35: "P", 37: "L", 38: "J", 40: "K", 45: "N", 46: "M"
            ]
            return letters[code] ?? "Key \(code)"
        }
    }
}

enum Hotkeys {
    static var recording = false

    static var layout: Hotkey {
        get { Hotkey.parse(UserDefaults.standard.string(forKey: "hotkeyLayout")) ?? .layoutDefault }
        set { UserDefaults.standard.set(newValue.stored, forKey: "hotkeyLayout") }
    }

    static var undo: Hotkey {
        get { Hotkey.parse(UserDefaults.standard.string(forKey: "hotkeyUndo")) ?? .undoDefault }
        set { UserDefaults.standard.set(newValue.stored, forKey: "hotkeyUndo") }
    }

    static var replace: Hotkey {
        get {
            let stored = Hotkey.parse(UserDefaults.standard.string(forKey: "hotkeyReplace"))
            if stored == nil || stored == .legacyReplace { return .replaceDefault }
            return stored ?? .replaceDefault
        }
        set { UserDefaults.standard.set(newValue.stored, forKey: "hotkeyReplace") }
    }

    static func reset() {
        layout = .layoutDefault
        undo = .undoDefault
        replace = .replaceDefault
    }

    static func conflict(_ candidate: Hotkey, ignoring: String) -> Bool {
        if reserved(candidate) { return true }
        let others: [(String, Hotkey)] = [("layout", layout), ("undo", undo), ("replace", replace)]
        for (name, current) in others where name != ignoring {
            if current == candidate {
                // Control tap is shared by layout switch and undo, and the mode decides the action.
                if candidate.isTap && Set([ignoring, name]) == Set(["layout", "undo"]) { continue }
                return true
            }
        }
        return false
    }

    static func conflictsWithReplace(_ candidate: Hotkey) -> Bool {
        reserved(candidate) || candidate == replace
    }

    private static func reserved(_ candidate: Hotkey) -> Bool { Hotkey.reserved(candidate) }
}

struct ModifierTap {
    private var started: TimeInterval?
    private var held = false

    mutating func cancel() { started = nil; held = false }

    mutating func update(down: Bool, alone: Bool, time: TimeInterval) -> Bool {
        defer { held = down }
        if down && !held && alone {
            started = time
            return false
        }
        defer { started = nil }
        guard !down, held, alone, let started else { return false }
        return time >= started && time - started <= 0.55
    }
}

struct DoubleShift {
    private var lastTap: TimeInterval?
    private var downAt: TimeInterval?
    private var downAlone = false

    mutating func cancel() {
        lastTap = nil
        downAt = nil
        downAlone = false
    }

    mutating func update(down: Bool, alone: Bool, both: Bool, time: TimeInterval) -> Bool {
        if both {
            cancel()
            return false
        }
        if down {
            downAt = time
            downAlone = alone
            return false
        }
        defer {
            downAt = nil
            downAlone = false
        }
        guard downAlone, alone, let downAt, time - downAt <= 0.45 else {
            lastTap = nil
            return false
        }
        if let lastTap, time - lastTap <= 0.4 {
            self.lastTap = nil
            return true
        }
        lastTap = time
        return false
    }
}
