import AppKit
import Combine

@MainActor
final class AgentCursor {
    static let shared = AgentCursor()

    private final class WeakOverlay {
        weak var view: AgentCursorOverlay?

        init(_ view: AgentCursorOverlay) {
            self.view = view
        }
    }

    private final class Tracking {
        weak var tab: Tab?
        weak var tabManager: TabManager?
        weak var window: NSWindow?
        var subscriptions: [AnyCancellable] = []

        init(tab: Tab, tabManager: TabManager, window: NSWindow) {
            self.tab = tab
            self.tabManager = tabManager
            self.window = window
        }
    }

    private var overlays: [Int: WeakOverlay] = [:]
    private var decayTasks: [Int: Task<Void, Never>] = [:]
    private var lastActions: [Int: Date] = [:]
    private var labels: [Int: String] = [:]
    private var trackings: [Int: Tracking] = [:]

    // Tells whether a tab is the active tab of a visible window.
    static func isOnScreen(_ tab: Tab, in browser: AgentBrowser?) -> Bool {
        browser?.tabManager.activeTab?.id == tab.id && browser?.window.occlusionState.contains(.visible) == true
    }

    // Starts watching a tab's window so the cursor comes back when the tab or window is shown again.
    func track(tabID: Int, tab: Tab, browser: AgentBrowser?) {
        guard let browser else { return }
        if let tracking = trackings[tabID], tracking.tabManager === browser.tabManager, tracking.window === browser.window {
            return
        }
        let tracking = Tracking(tab: tab, tabManager: browser.tabManager, window: browser.window)
        tracking.subscriptions = [
            browser.tabManager.$activeTab.dropFirst().sink { [weak self] newActive in
                self?.refresh(tabID, activeTabID: newActive?.id)
            },
            NotificationCenter.default
                .publisher(for: NSWindow.didChangeOcclusionStateNotification, object: browser.window)
                .sink { [weak self] _ in self?.refresh(tabID, activeTabID: nil) }
        ]
        trackings[tabID] = tracking
    }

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
        lastActions[tabID] = Date()
        labels[tabID] = label
        guard isOnScreen, let target = point ?? previous else {
            hide(tabID)
            return
        }
        let overlay = overlay(for: tabID, on: page)
        overlay.setLabel(label)
        if !overlay.isPointerVisible || previous == nil {
            overlay.place(at: viewPoint(previous ?? target, page: page))
        }
        overlay.setOpacity(AgentCursorPhase.active.opacity, duration: 0.15)
        scheduleDecay(tabID)
        if previous != target {
            overlay.glide(to: viewPoint(target, page: page))
            try? await Task.sleep(nanoseconds: UInt64(AgentCursorOverlay.glideDuration * 1_000_000_000))
        }
        if click { overlay.ripple() }
        lastActions[tabID] = Date()
        scheduleDecay(tabID)
    }

    // Removes a tab's cursor, its stored position and its watchers.
    func remove(_ tabID: Int) {
        decayTasks.removeValue(forKey: tabID)?.cancel()
        overlays.removeValue(forKey: tabID)?.view?.removeFromSuperview()
        trackings[tabID] = nil
        lastActions[tabID] = nil
        labels[tabID] = nil
        AgentCursorState.shared.remove(tabID)
    }

    // Puts the cursor back at its last position in the phase its last action gives, or hides it.
    private func refresh(_ tabID: Int, activeTabID: UUID?) {
        guard let tracking = trackings[tabID], let tab = tracking.tab, !tab.isDeleted else {
            remove(tabID)
            return
        }
        let activeID = activeTabID ?? tracking.tabManager?.activeTab?.id
        let visible = tracking.window?.occlusionState.contains(.visible) == true
        guard activeID == tab.id, visible,
              let page = AgentTabRegistry.shared.webKitPage(for: tab),
              let position = AgentCursorState.shared.position(of: tabID),
              let last = lastActions[tabID],
              AgentCursorPhase.phase(secondsSinceAction: Date().timeIntervalSince(last)) != .hidden
        else {
            hide(tabID)
            return
        }
        let overlay = overlay(for: tabID, on: page)
        overlay.setLabel(labels[tabID] ?? "")
        overlay.place(at: viewPoint(position, page: page))
        scheduleDecay(tabID)
    }

    // Hides a tab's cursor at once, keeping its position.
    private func hide(_ tabID: Int) {
        decayTasks.removeValue(forKey: tabID)?.cancel()
        overlays[tabID]?.view?.setOpacity(0, duration: 0)
    }

    // Applies the phase of the last action now and at each later change until the cursor is hidden.
    private func scheduleDecay(_ tabID: Int) {
        decayTasks[tabID]?.cancel()
        decayTasks[tabID] = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, let last = lastActions[tabID] else { return }
                let elapsed = Date().timeIntervalSince(last)
                let phase = AgentCursorPhase.phase(secondsSinceAction: elapsed)
                overlays[tabID]?.view?.setOpacity(phase.opacity, duration: phase == .active ? 0.15 : 0.4)
                guard let delay = AgentCursorPhase.secondsUntilChange(afterSeconds: elapsed) else { return }
                try? await Task.sleep(nanoseconds: UInt64(max(delay, 0.05) * 1_000_000_000))
            }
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
