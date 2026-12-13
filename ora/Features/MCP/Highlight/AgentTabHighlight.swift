import AppKit
import Combine
import SwiftUI

@MainActor
final class AgentTabHighlight {
    static let shared = AgentTabHighlight()

    private final class Entry {
        weak var overlay: AgentTabHighlightOverlay?
        weak var tab: Tab?
        let colorIndex: Int
        var lastAction: Date?
        var restTask: Task<Void, Never>?
        var subscription: AnyCancellable?

        init(tab: Tab, colorIndex: Int) {
            self.tab = tab
            self.colorIndex = colorIndex
        }
    }

    private var entries: [Int: Entry] = [:]

    // Marks a tab a live session controls with a border in its group colour.
    func start(tabID: Int, tab: Tab, colorIndex: Int, page: AgentPage, browser: AgentBrowser?) {
        remove(tabID)
        let entry = Entry(tab: tab, colorIndex: colorIndex)
        entries[tabID] = entry
        entry.subscription = browser?.tabManager.$activeTab.dropFirst().sink { [weak self] _ in
            Task { @MainActor in self?.restore(tabID) }
        }
        attach(tabID, to: page)
        applyOpacity(tabID, duration: 0.2)
    }

    // Shows the border at full strength for 3 s after an acting tool call, then lets it rest.
    func pulse(tabID: Int) {
        guard let entry = entries[tabID] else { return }
        entry.lastAction = Date()
        applyOpacity(tabID, duration: 0.15)
        entry.restTask?.cancel()
        entry.restTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(AgentCursorPhase.activeDuration * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.applyOpacity(tabID, duration: 0.4)
        }
    }

    // Puts the border back on a new page wrapper of a marked tab.
    func reattach(tabID: Int, page: AgentPage) {
        guard entries[tabID] != nil else { return }
        attach(tabID, to: page)
        applyOpacity(tabID, duration: 0)
    }

    // Removes a tab's border when its session ends or the tab closes.
    func remove(_ tabID: Int) {
        guard let entry = entries.removeValue(forKey: tabID) else { return }
        entry.restTask?.cancel()
        entry.subscription = nil
        entry.overlay?.setOpacity(
            AgentHighlightOpacity.value(isSessionLive: false, secondsSinceAction: nil), duration: 0
        )
        entry.overlay?.removeFromSuperview()
    }

    // Re-attaches the border when its tab comes on screen.
    private func restore(_ tabID: Int) {
        guard let entry = entries[tabID], let tab = entry.tab, !tab.isDeleted else {
            remove(tabID)
            return
        }
        guard let page = AgentTabRegistry.shared.webKitPage(for: tab) else { return }
        attach(tabID, to: page)
    }

    // Sets the border opacity from the live state and the time since the last action.
    private func applyOpacity(_ tabID: Int, duration: TimeInterval) {
        guard let entry = entries[tabID] else { return }
        let seconds = entry.lastAction.map { Date().timeIntervalSince($0) }
        entry.overlay?.setOpacity(
            AgentHighlightOpacity.value(isSessionLive: true, secondsSinceAction: seconds), duration: duration
        )
    }

    // Adds the border to the page's view, below the cursor overlay, when it is missing or moved.
    private func attach(_ tabID: Int, to page: AgentPage) {
        guard let entry = entries[tabID] else { return }
        let host = page.overlayHost
        if let existing = entry.overlay, existing.superview === host { return }
        entry.overlay?.removeFromSuperview()
        let overlay = AgentTabHighlightOverlay(
            frame: host.bounds, color: NSColor(AgentGroupPalette.color(at: entry.colorIndex))
        )
        if let cursor = host.subviews.first(where: { $0 is AgentCursorOverlay }) {
            host.addSubview(overlay, positioned: .below, relativeTo: cursor)
        } else {
            host.addSubview(overlay, positioned: .above, relativeTo: nil)
        }
        entry.overlay = overlay
        applyOpacity(tabID, duration: 0)
    }
}
