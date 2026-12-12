import AppKit

enum MacKeyCodes {
    static let unknown: UInt16 = 0xFFFF

    private static let characterRows: [(UInt16, Character, Character)] = [
        (0, "a", "A"), (1, "s", "S"), (2, "d", "D"), (3, "f", "F"), (4, "h", "H"), (5, "g", "G"), (6, "z", "Z"),
        (7, "x", "X"), (8, "c", "C"), (9, "v", "V"), (11, "b", "B"), (12, "q", "Q"), (13, "w", "W"), (14, "e", "E"),
        (15, "r", "R"), (16, "y", "Y"), (17, "t", "T"), (18, "1", "!"), (19, "2", "@"), (20, "3", "#"),
        (21, "4", "$"), (22, "6", "^"), (23, "5", "%"), (24, "=", "+"), (25, "9", "("), (26, "7", "&"),
        (27, "-", "_"), (28, "8", "*"), (29, "0", ")"), (30, "]", "}"), (31, "o", "O"), (32, "u", "U"),
        (33, "[", "{"), (34, "i", "I"), (35, "p", "P"), (37, "l", "L"), (38, "j", "J"), (39, "'", "\""),
        (40, "k", "K"), (41, ";", ":"), (42, "\\", "|"), (43, ",", "<"), (44, "/", "?"), (45, "n", "N"),
        (46, "m", "M"), (47, ".", ">"), (50, "`", "~")
    ]

    private static let named: [String: (UInt16, Int)] = [
        "Enter": (36, 0x0D), "Tab": (48, 0x09), "Escape": (53, 0x1B), "Backspace": (51, 0x7F),
        "Delete": (117, NSDeleteFunctionKey), " ": (49, 0x20), "ArrowUp": (126, NSUpArrowFunctionKey),
        "ArrowDown": (125, NSDownArrowFunctionKey), "ArrowLeft": (123, NSLeftArrowFunctionKey),
        "ArrowRight": (124, NSRightArrowFunctionKey), "Home": (115, NSHomeFunctionKey), "End": (119, NSEndFunctionKey),
        "PageUp": (116, NSPageUpFunctionKey), "PageDown": (121, NSPageDownFunctionKey),
        "Insert": (114, NSHelpFunctionKey), "F1": (122, NSF1FunctionKey), "F2": (120, NSF2FunctionKey),
        "F3": (99, NSF3FunctionKey), "F4": (118, NSF4FunctionKey), "F5": (96, NSF5FunctionKey),
        "F6": (97, NSF6FunctionKey), "F7": (98, NSF7FunctionKey), "F8": (100, NSF8FunctionKey),
        "F9": (101, NSF9FunctionKey), "F10": (109, NSF10FunctionKey), "F11": (103, NSF11FunctionKey),
        "F12": (111, NSF12FunctionKey)
    ]

    // Returns the macOS virtual key code and the NSEvent characters of a DOM key value.
    static func lookup(key: String) -> (code: UInt16, characters: String) {
        if let (code, scalar) = named[key], let unicode = UnicodeScalar(scalar) {
            return (code, String(Character(unicode)))
        }
        guard key.count == 1, let character = key.first else { return (unknown, key) }
        let row = characterRows.first { $0.1 == character || $0.2 == character }
        return (row?.0 ?? unknown, key)
    }

    // Returns the character a key gives without Shift, for charactersIgnoringModifiers.
    static func unshifted(_ characters: String) -> String {
        guard characters.count == 1, let character = characters.first,
              let row = characterRows.first(where: { $0.2 == character })
        else {
            return characters
        }
        return String(row.1)
    }

    // Tells whether a key is a function key (arrows, F-keys, Home...), which NSEvent marks with a flag.
    static func isFunctionKey(_ characters: String) -> Bool {
        guard let scalar = characters.unicodeScalars.first?.value else { return false }
        return (0xF700 ... 0xF8FF).contains(scalar)
    }
}
