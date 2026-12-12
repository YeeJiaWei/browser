import Foundation

@MainActor
enum ComputerTool {
    typealias Action = @MainActor (ComputerRequest) async throws -> [ToolContent]

    static let rightClickNote = "Sent as script events (isTrusted=false): a native right-click would open "
        + "Ora's context menu on the user's screen."

    static let dragMoveNote = "Press and release were native, but the native mouse moves did not reach the page, "
        + "so Ora sent the moves as script events (isTrusted=false). A native text selection or drag-and-drop "
        + "does not happen."

    private static let actions: [String: Action] = [
        "screenshot": ComputerCapture.screenshot,
        "zoom": ComputerCapture.zoom,
        "left_click": click,
        "right_click": click,
        "double_click": click,
        "triple_click": click,
        "hover": hover,
        "left_click_drag": drag,
        "type": ComputerKeyboard.type,
        "key": ComputerKeyboard.key,
        "scroll": ComputerScroll.scroll,
        "scroll_to": scrollTo,
        "wait": wait
    ]

    // Tool `computer`: mouse, keyboard, scroll, screenshot, zoom and wait actions.
    static func computer(_ context: ToolContext) async throws -> [ToolContent] {
        _ = try context.arguments.tabID()
        guard let action = context.arguments.string("action") else { throw AgentError("action is required.") }
        let owned = try await PageTools.ownedPage(context)
        let modifiers = try KeyModifiers.parse(context.arguments.string("modifiers") ?? "")
        guard let run = actions[action] else { throw AgentError("Unknown action \"\(action)\".") }
        let request = ComputerRequest(
            context: context, action: action, tabID: owned.id, tab: owned.tab, page: owned.page, modifiers: modifiers
        )
        return try await run(request)
    }

    // Returns the note added when an action fell back to script events.
    static func fallbackNote(_ what: String) -> String {
        "The native \(what) did not reach the page, so Ora sent script events (isTrusted=false)."
    }

    // Actions `left_click`, `right_click`, `double_click`, `triple_click`.
    private static func click(_ request: ComputerRequest) async throws -> [ToolContent] {
        let point = try await request.target()
        let times = ["double_click": 2, "triple_click": 3][request.action] ?? 1
        let text = "\(request.action) at \(ComputerRequest.point(point))."
        let fallback: [String: Any] = [
            "kind": "click", "x": point.x, "y": point.y, "count": times,
            "button": request.action == "right_click" ? 2 : 0
        ]
        await request.showCursor(at: point, click: true)
        if request.action == "right_click" {
            try await InputProbe.fallback(request.page, fallback, modifiers: request.modifiers)
            return [.text("\(text) \(rightClickNote)")]
        }
        _ = try await InputProbe.arm(request.page)
        try request.page.sendMouse(AgentMouseEvent(phase: .move, point: point, modifiers: request.modifiers))
        for count in 1 ... times {
            try request.page.sendMouse(AgentMouseEvent(phase: .down, point: point, clickCount: count, modifiers: request.modifiers))
            try request.page.sendMouse(AgentMouseEvent(phase: .up, point: point, clickCount: count, modifiers: request.modifiers))
        }
        if await InputProbe.wait(request.page, type: "mouseup", count: times).seen {
            return [.text(text)]
        }
        try await InputProbe.fallback(request.page, fallback, modifiers: request.modifiers)
        return [.text("\(text) \(fallbackNote("click"))")]
    }

    // Action `hover`: moves the mouse to a point.
    private static func hover(_ request: ComputerRequest) async throws -> [ToolContent] {
        let point = try await request.target()
        let text = "Hovered at \(ComputerRequest.point(point))."
        await request.showCursor(at: point)
        _ = try await InputProbe.arm(request.page)
        try request.page.sendMouse(AgentMouseEvent(phase: .move, point: point, modifiers: request.modifiers))
        if await InputProbe.wait(request.page, type: "mousemove").seen {
            return [.text(text)]
        }
        let fallback: [String: Any] = ["kind": "move", "x": point.x, "y": point.y]
        try await InputProbe.fallback(request.page, fallback, modifiers: request.modifiers)
        return [.text("\(text) \(fallbackNote("mouse move"))")]
    }

    // Action `left_click_drag`: presses at start_coordinate, moves to coordinate and releases.
    private static func drag(_ request: ComputerRequest) async throws -> [ToolContent] {
        let start = try await request.target("start_coordinate")
        let end = try await request.target("coordinate")
        let middle = CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
        let text = "Dragged from \(ComputerRequest.point(start)) to \(ComputerRequest.point(end))."
        let modifiers = request.modifiers
        await request.showCursor(at: start)
        _ = try await InputProbe.arm(request.page)
        try request.page.sendMouse(AgentMouseEvent(phase: .move, point: start, modifiers: modifiers))
        try request.page.sendMouse(AgentMouseEvent(phase: .down, point: start, clickCount: 1, modifiers: modifiers))
        try request.page.sendMouse(AgentMouseEvent(phase: .drag, point: middle, modifiers: modifiers))
        await request.showCursor(at: end)
        try request.page.sendMouse(AgentMouseEvent(phase: .drag, point: end, modifiers: modifiers))
        try request.page.sendMouse(AgentMouseEvent(phase: .up, point: end, clickCount: 1, modifiers: modifiers))
        var fallback: [String: Any] = ["kind": "drag", "x": start.x, "y": start.y, "x2": end.x, "y2": end.y]
        guard await InputProbe.wait(request.page, type: "mouseup").seen else {
            try await InputProbe.fallback(request.page, fallback, modifiers: modifiers)
            return [.text("\(text) \(fallbackNote("drag"))")]
        }
        if await InputProbe.wait(request.page, type: "mousemove", timeout: 0.1).seen {
            return [.text(text)]
        }
        fallback["kind"] = "drag_move"
        fallback["x"] = middle.x
        fallback["y"] = middle.y
        try await InputProbe.fallback(request.page, fallback, modifiers: modifiers)
        return [.text("\(text) \(dragMoveNote)")]
    }

    // Action `scroll_to`: scrolls a ref into view.
    private static func scrollTo(_ request: ComputerRequest) async throws -> [ToolContent] {
        guard let reference = request.arguments.string("ref") else { throw AgentError("ref is required for scroll_to.") }
        let point = try await request.refPoint(reference)
        return [.text("Scrolled \(reference) into view; its centre is at \(ComputerRequest.point(point)).")]
    }

    // Action `wait`: waits up to 10 seconds.
    private static func wait(_ request: ComputerRequest) async throws -> [ToolContent] {
        let seconds = min(max(request.arguments.number("duration") ?? 1, 0), 10)
        try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
        return [.text("Waited \(ComputerRequest.number(seconds)) s.")]
    }
}
