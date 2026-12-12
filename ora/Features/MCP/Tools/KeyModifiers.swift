import AppKit

struct KeyModifiers: OptionSet, Equatable {
    let rawValue: Int

    static let alt = KeyModifiers(rawValue: 1)
    static let ctrl = KeyModifiers(rawValue: 2)
    static let meta = KeyModifiers(rawValue: 4)
    static let shift = KeyModifiers(rawValue: 8)

    // Maps a modifier name to its flag.
    static func named(_ name: String) -> KeyModifiers? {
        switch name.lowercased() {
        case "alt", "option", "opt": .alt
        case "ctrl", "control": .ctrl
        case "cmd", "meta", "command", "super", "win": .meta
        case "shift": .shift
        default: nil
        }
    }

    // Parses a modifier list such as "cmd+shift".
    static func parse(_ text: String) throws -> KeyModifiers {
        try text.split(whereSeparator: { "+ ,".contains($0) }).reduce(into: KeyModifiers()) { result, part in
            guard let flag = named(String(part)) else { throw AgentError("Unknown modifier \"\(part)\".") }
            result.insert(flag)
        }
    }

    var eventFlags: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if contains(.alt) { flags.insert(.option) }
        if contains(.ctrl) { flags.insert(.control) }
        if contains(.meta) { flags.insert(.command) }
        if contains(.shift) { flags.insert(.shift) }
        return flags
    }
}
