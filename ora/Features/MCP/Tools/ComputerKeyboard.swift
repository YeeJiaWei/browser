import Foundation

@MainActor
enum ComputerKeyboard {
    static let maxKeyPresses = 100
    static let noFieldNote = "No text field has focus, so the text went nowhere. Click a field first."

    // Action `type`: inserts text into the focused element, as the keyboard's text input does.
    static func type(_ request: ComputerRequest) async throws -> [ToolContent] {
        guard let value = request.arguments.string("text") else { throw AgentError("text is required for type.") }
        let text = "Typed \(value.count) characters."
        await request.showCursor(at: nil)
        let hasField = try await InputProbe.arm(request.page)
        request.page.insertText(value)
        guard !value.isEmpty else { return [.text(text)] }
        if await InputProbe.wait(request.page, type: "input").seen {
            return [.text(text)]
        }
        guard hasField else { return [.text("\(text) \(noFieldNote)")] }
        try await InputProbe.fallback(request.page, ["mode": "text", "text": value])
        return [.text("\(text) \(ComputerTool.fallbackNote("text input"))")]
    }

    // Action `key`: presses each space-separated key combo, repeat times.
    static func key(_ request: ComputerRequest) async throws -> [ToolContent] {
        guard let combos = request.arguments.string("text") else {
            throw AgentError("text is required for key (e.g. \"Enter\" or \"cmd+a\").")
        }
        let presses = try combos.split(whereSeparator: \.isWhitespace).map { try KeyPress.parse(String($0)) }
        guard !presses.isEmpty else {
            throw AgentError("text must name the keys to press, e.g. \"Enter\" or \"cmd+a\".")
        }
        let repeatCount = Int(min(max(try request.arguments.optionalNumber("repeat") ?? 1, 1), 100))
        guard presses.count * repeatCount <= maxKeyPresses else {
            let total = presses.count * repeatCount
            throw AgentError("One key call allows at most \(maxKeyPresses) key presses (keys x repeat); this call has \(total).")
        }
        var text = "Pressed \(combos)\(repeatCount > 1 ? " x\(repeatCount)" : "")."
        await request.showCursor(at: nil)
        _ = try await InputProbe.arm(request.page)
        for _ in 0 ..< repeatCount {
            for press in presses {
                try request.page.sendKey(press, isDown: true)
                if let command = press.command { request.page.performEditingCommand(command) }
                try request.page.sendKey(press, isDown: false)
            }
        }
        let expected = presses.count * repeatCount
        if await InputProbe.wait(request.page, type: "keyup", count: expected, timeout: 1.5).seen {
            return [.text(text)]
        }
        for _ in 0 ..< repeatCount {
            for press in presses {
                try await InputProbe.fallback(request.page, fallbackArguments(press), modifiers: press.modifiers)
            }
        }
        text += " \(ComputerTool.fallbackNote("key events"))"
        return [.text(text)]
    }

    // Returns the script-event fallback arguments of a key press.
    private static func fallbackArguments(_ press: KeyPress) -> [String: Any] {
        ["mode": "key", "key": press.key, "code": press.code, "keyCode": press.keyCode, "text": press.text ?? ""]
    }
}
