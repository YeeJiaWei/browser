import Foundation

@MainActor
struct ComputerRequest {
    let context: ToolContext
    let action: String
    let tabID: Int
    let tab: Tab
    let page: AgentPage
    let modifiers: KeyModifiers

    var arguments: ToolArguments {
        context.arguments
    }

    // Returns the point an action targets: a ref, else a coordinate argument.
    func target(_ key: String = "coordinate") async throws -> CGPoint {
        if key == "coordinate", let reference = arguments.string("ref") {
            return try await refPoint(reference)
        }
        guard let values = arguments.numbers(key, count: 2) else {
            throw AgentError("\(key) [x, y] or ref is required for this action.")
        }
        return CGPoint(x: values[0], y: values[1])
    }

    // Scrolls a ref into view and returns the centre of its box.
    func refPoint(_ reference: String) async throws -> CGPoint {
        try await Self.refPoint(reference, on: page)
    }

    // Scrolls a ref of a page into view and returns the centre of its box.
    static func refPoint(_ reference: String, on page: AgentPage) async throws -> CGPoint {
        let value = try await AgentScripts.run("ref_point", arguments: ["ref": reference], on: page) as? [String: Any]
        guard let x = (value?["x"] as? NSNumber)?.doubleValue, let y = (value?["y"] as? NSNumber)?.doubleValue else {
            throw AgentError("The element has no position.")
        }
        return CGPoint(x: x, y: y)
    }

    // Sends one native mouse event with the request's modifiers.
    func mouse(_ phase: AgentMouseEvent.Phase, at point: CGPoint, clicks: Int = 0) throws {
        try page.sendMouse(AgentMouseEvent(phase: phase, point: point, clickCount: clicks, modifiers: modifiers))
    }

    // Shows the session's cursor over the tab when it is on screen: glides to a point, ripples on a click.
    func showCursor(at point: CGPoint?, click: Bool = false) async {
        await Self.showCursor(context: context, tabID: tabID, tab: tab, page: page, at: point, click: click)
    }

    // Shows the cursor where it is; with no position yet, at the focused element or the viewport centre.
    func showCursorInPlace() async {
        guard AgentCursorState.shared.position(of: tabID) == nil else {
            await showCursor(at: nil)
            return
        }
        await showCursor(at: await focusedElementCentre())
    }

    // Shows a session tab's cursor when the tab is on screen: glides to a point, ripples on a click.
    static func showCursor(
        context: ToolContext, tabID: Int, tab: Tab, page: AgentPage, at point: CGPoint?, click: Bool = false
    ) async {
        let browser = context.windows.current()
        AgentCursor.shared.track(tabID: tabID, tab: tab, browser: browser)
        AgentTabHighlight.shared.pulse(tabID: tabID)
        await AgentCursor.shared.act(
            tabID: tabID, page: page, at: point, label: context.sessionName,
            isOnScreen: AgentCursor.isOnScreen(tab, in: browser), click: click
        )
    }

    // Returns the centre of the focused element, else of the viewport.
    private func focusedElementCentre() async -> CGPoint? {
        let script = """
        (() => {
          const el = document.activeElement;
          const r = el && el !== document.body && el !== document.documentElement ? el.getBoundingClientRect() : null;
          if (r && r.width > 0 && r.height > 0) return [r.left + r.width / 2, r.top + r.height / 2];
          return [innerWidth / 2, innerHeight / 2];
        })()
        """
        guard let values = try? await page.evaluate(script, in: .isolated) as? [Any], values.count == 2,
              let x = (values[0] as? NSNumber)?.doubleValue, let y = (values[1] as? NSNumber)?.doubleValue,
              x.isFinite, y.isFinite
        else { return nil }
        return CGPoint(x: x, y: y)
    }

    // Formats a number as Rust's default float display does (no ".0" on whole numbers).
    static func number(_ value: Double) -> String {
        value.rounded() == value && abs(value) < 1e15 ? String(Int(value)) : String(value)
    }

    // Formats a point with whole numbers, as "(x, y)".
    static func point(_ point: CGPoint) -> String {
        String(format: "(%.0f, %.0f)", point.x, point.y)
    }
}
