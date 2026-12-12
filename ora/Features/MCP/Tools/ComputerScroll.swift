import Foundation

@MainActor
enum ComputerScroll {
    static let fallbackNote = "The native scroll did not move the page, "
        + "so Ora scrolled it with a script (no wheel event)."

    // Action `scroll`: a wheel scroll at a point (default the viewport centre), 100 CSS px per tick.
    static func scroll(_ request: ComputerRequest) async throws -> [ToolContent] {
        let point: CGPoint
        if request.arguments.values["coordinate"] != nil || request.arguments.string("ref") != nil {
            point = try await request.target()
        } else {
            let viewport = try await PageViewport.read(request.page)
            point = CGPoint(x: viewport.width / 2, y: viewport.height / 2)
        }
        let amount = min(max(try request.arguments.optionalNumber("scroll_amount") ?? 3, 0), 50) * 100
        let direction = request.arguments.string("scroll_direction") ?? "down"
        let delta: CGVector = switch direction {
        case "up": CGVector(dx: 0, dy: -amount)
        case "down": CGVector(dx: 0, dy: amount)
        case "left": CGVector(dx: -amount, dy: 0)
        case "right": CGVector(dx: amount, dy: 0)
        default: throw AgentError("scroll_direction \"\(direction)\" must be up, down, left or right.")
        }
        let text = String(format: "Scrolled by (%.0f, %.0f) at ", delta.dx, delta.dy)
            + "\(ComputerRequest.point(point))."
        await request.showCursor(at: point)
        let before = try await scrollState(request.page, at: point)
        _ = try await InputProbe.arm(request.page)
        try request.page.sendScroll(at: point, delta: delta, modifiers: request.modifiers)
        _ = await InputProbe.wait(request.page, type: "wheel")
        await waitUntilSettled(request.page)
        let movedNatively = try await scrollState(request.page, at: point) != before
        if amount == 0 || movedNatively {
            return [.text(text)]
        }
        let fallback: [String: Any] = ["mode": "scroll", "x": point.x, "y": point.y, "dx": delta.dx, "dy": delta.dy]
        try await InputProbe.fallback(request.page, fallback)
        await waitUntilSettled(request.page)
        let movedByScript = try await scrollState(request.page, at: point) != before
        return [.text(movedByScript ? "\(text) \(fallbackNote)" : text)]
    }

    // Returns the scroll offsets of the window and of every element above a point.
    private static func scrollState(_ page: AgentPage, at point: CGPoint) async throws -> String {
        let script = """
        (() => {
          const offsets = [window.scrollX, window.scrollY];
          for (let node = document.elementFromPoint(\(point.x), \(point.y)); node; node = node.parentElement) {
            offsets.push(node.scrollLeft, node.scrollTop);
          }
          return JSON.stringify(offsets);
        })()
        """
        return try await page.evaluate(script, in: .isolated) as? String ?? ""
    }

    // Waits until the page stops scrolling (smooth scroll), up to 1.5 s.
    private static func waitUntilSettled(_ page: AgentPage) async {
        let read = "[window.scrollX, window.scrollY].join(',')"
        var last = try? await page.evaluate(read, in: .isolated) as? String
        var still = 0
        for _ in 0 ..< 30 where still < 4 {
            try? await Task.sleep(nanoseconds: 50_000_000)
            let now = try? await page.evaluate(read, in: .isolated) as? String
            still = now == last ? still + 1 : 0
            last = now
        }
    }
}
