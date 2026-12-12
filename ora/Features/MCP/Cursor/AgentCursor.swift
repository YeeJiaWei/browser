import AppKit

@MainActor
final class AgentCursor {
    static let shared = AgentCursor()
    static let idleTimeout: TimeInterval = 3

    private final class WeakOverlay {
        weak var view: AgentCursorOverlay?

        init(_ view: AgentCursorOverlay) {
            self.view = view
        }
    }

    private var overlays: [Int: WeakOverlay] = [:]
    private var fadeTasks: [Int: Task<Void, Never>] = [:]

    // Shows the session's cursor for an action: glides to a CSS point (or stays put), ripples on a click.
    func act(
        tabID: Int,
        page: AgentPage,
        at point: CGPoint?,
        label: String,
        isOnScreen: Bool,
        click: Bool = false
    ) async {
        let previous = AgentCursorState.shared.position(of: tabID)
        if let point { AgentCursorState.shared.setPosition(point, of: tabID) }
        guard isOnScreen, let target = point ?? previous else {
            hide(tabID)
            return
        }
        let overlay = overlay(for: tabID, on: page)
        overlay.setLabel(label)
        if !overlay.isPointerVisible || previous == nil {
            overlay.place(at: viewPoint(previous ?? target, page: page))
            overlay.setVisible(true, duration: 0.15)
        }
        scheduleFade(tabID)
        if previous != target {
            overlay.glide(to: viewPoint(target, page: page))
            try? await Task.sleep(nanoseconds: UInt64(AgentCursorOverlay.glideDuration * 1_000_000_000))
        }
        if click { overlay.ripple() }
    }

    // Removes a tab's cursor and its stored position.
    func remove(_ tabID: Int) {
        fadeTasks.removeValue(forKey: tabID)?.cancel()
        overlays.removeValue(forKey: tabID)?.view?.removeFromSuperview()
        AgentCursorState.shared.remove(tabID)
    }

    // Hides a tab's cursor at once, keeping its position.
    private func hide(_ tabID: Int) {
        fadeTasks.removeValue(forKey: tabID)?.cancel()
        overlays[tabID]?.view?.setVisible(false, duration: 0)
    }

    // Fades the cursor out after the idle timeout, restarting the timer on each action.
    private func scheduleFade(_ tabID: Int) {
        fadeTasks[tabID]?.cancel()
        fadeTasks[tabID] = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(Self.idleTimeout * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.overlays[tabID]?.view?.setVisible(false, duration: 0.4)
        }
    }

    // Returns the tab's overlay, adding it on top of the page's view when missing or moved.
    private func overlay(for tabID: Int, on page: AgentPage) -> AgentCursorOverlay {
        let host = page.overlayHost
        if let existing = overlays[tabID]?.view, existing.superview === host {
            if host.subviews.last !== existing {
                host.addSubview(existing, positioned: .above, relativeTo: nil)
            }
            return existing
        }
        overlays[tabID]?.view?.removeFromSuperview()
        let overlay = AgentCursorOverlay(frame: host.bounds)
        host.addSubview(overlay, positioned: .above, relativeTo: nil)
        overlays[tabID] = WeakOverlay(overlay)
        return overlay
    }

    // Converts a CSS point of the viewport to a top-left point of the overlay.
    private func viewPoint(_ point: CGPoint, page: AgentPage) -> CGPoint {
        CGPoint(x: point.x * page.pageScale, y: point.y * page.pageScale)
    }
}
