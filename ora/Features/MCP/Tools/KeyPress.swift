import Foundation

struct KeyPress: Equatable {
    let key: String
    let code: String
    let keyCode: Int
    let text: String?
    let modifiers: KeyModifiers
    let command: String?

    static let clipboardRefusal = "The clipboard is not available to the agent. Use the type action to enter text."

    // Parses one key combo such as "cmd+a", "Enter" or "shift+Tab".
    static func parse(_ combo: String) throws -> KeyPress {
        let parts = combo.components(separatedBy: "+")
        let keyPart: String
        let modifierParts: ArraySlice<String>
        if parts.count >= 2, parts[parts.count - 1].isEmpty, parts[parts.count - 2].isEmpty {
            keyPart = "+"
            modifierParts = parts.dropLast(2)
        } else {
            keyPart = parts.last ?? ""
            modifierParts = parts.dropLast()
        }
        guard !keyPart.isEmpty else { throw AgentError("Empty key.") }
        var modifiers = KeyModifiers()
        for part in modifierParts {
            guard let flag = KeyModifiers.named(part) else {
                throw AgentError("Unknown modifier \"\(part)\" in \"\(combo)\".")
            }
            modifiers.insert(flag)
        }
        let printable = modifiers.isDisjoint(with: [.ctrl, .meta, .alt])
        if let (key, code, keyCode) = namedKey(keyPart) {
            let text: String? = switch key {
            case "Enter": "\r"
            case " ": " "
            default: nil
            }
            return KeyPress(
                key: key, code: code, keyCode: keyCode, text: printable ? text : nil, modifiers: modifiers, command: nil
            )
        }
        return try characterKey(keyPart, modifiers: modifiers, printable: printable)
    }

    // Builds the press of a single character key.
    private static func characterKey(_ keyPart: String, modifiers: KeyModifiers, printable: Bool) throws -> KeyPress {
        guard keyPart.count == 1, let character = keyPart.first else {
            throw AgentError("Unknown key \"\(keyPart)\".")
        }
        if isClipboardShortcut(Character(character.lowercased()), modifiers: modifiers) {
            throw AgentError(clipboardRefusal)
        }
        let key: String
        let code: String
        let keyCode: Int
        if character.isASCII, character.isLetter {
            let upper = character.uppercased()
            key = modifiers.contains(.shift) || character.isUppercase ? upper : character.lowercased()
            code = "Key\(upper)"
            keyCode = Int(upper.unicodeScalars.first?.value ?? 0)
        } else if character.isASCII, character.isNumber {
            key = String(character)
            code = "Digit\(character)"
            keyCode = Int(character.unicodeScalars.first?.value ?? 0)
        } else {
            key = String(character)
            code = ""
            keyCode = 0
        }
        return KeyPress(
            key: key,
            code: code,
            keyCode: keyCode,
            text: printable ? key : nil,
            modifiers: modifiers,
            command: editingCommand(Character(character.lowercased()), modifiers: modifiers)
        )
    }

    // Returns key, code and Windows key code of a named (non-character) key.
    private static func namedKey(_ name: String) -> (String, String, Int)? {
        let table: [String: (String, String, Int)] = [
            "enter": ("Enter", "Enter", 13), "return": ("Enter", "Enter", 13), "tab": ("Tab", "Tab", 9),
            "escape": ("Escape", "Escape", 27), "esc": ("Escape", "Escape", 27),
            "backspace": ("Backspace", "Backspace", 8), "delete": ("Delete", "Delete", 46),
            "del": ("Delete", "Delete", 46), "space": (" ", "Space", 32),
            "arrowup": ("ArrowUp", "ArrowUp", 38), "up": ("ArrowUp", "ArrowUp", 38),
            "arrowdown": ("ArrowDown", "ArrowDown", 40), "down": ("ArrowDown", "ArrowDown", 40),
            "arrowleft": ("ArrowLeft", "ArrowLeft", 37), "left": ("ArrowLeft", "ArrowLeft", 37),
            "arrowright": ("ArrowRight", "ArrowRight", 39), "right": ("ArrowRight", "ArrowRight", 39),
            "home": ("Home", "Home", 36), "end": ("End", "End", 35), "pageup": ("PageUp", "PageUp", 33),
            "pagedown": ("PageDown", "PageDown", 34), "insert": ("Insert", "Insert", 45)
        ]
        let lower = name.lowercased()
        if let found = table[lower] { return found }
        guard lower.hasPrefix("f"), let number = Int(lower.dropFirst()), (1 ... 12).contains(number) else { return nil }
        return ("F\(number)", "F\(number)", 111 + number)
    }

    // Tells whether a shortcut is cut, copy or paste.
    private static func isClipboardShortcut(_ letter: Character, modifiers: KeyModifiers) -> Bool {
        !modifiers.isDisjoint(with: [.meta, .ctrl]) && "cxv".contains(letter)
    }

    // Returns the editing command a shortcut runs (a key event alone does not run it).
    private static func editingCommand(_ letter: Character, modifiers: KeyModifiers) -> String? {
        guard !modifiers.isDisjoint(with: [.meta, .ctrl]), !modifiers.contains(.alt) else { return nil }
        switch (letter, modifiers.contains(.shift)) {
        case ("a", false): return "selectAll"
        default: return nil
        }
    }
}
