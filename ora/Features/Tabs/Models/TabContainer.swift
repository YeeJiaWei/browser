import Foundation
import SwiftData

// MARK: - TabContainer

@Model
class TabContainer: ObservableObject, Identifiable {
    var id: UUID
    var name: String
    var emoji: String
    var colorHex: String?
    var createdAt: Date
    var lastAccessedAt: Date

    @Relationship(deleteRule: .cascade) var tabs: [Tab] = []
    @Relationship(deleteRule: .cascade) var folders: [Folder] = []
    @Relationship var history: [History] = []

    init(
        id: UUID = UUID(),
        name: String = "Default",
        isActive: Bool = true,
        emoji: String = "💩"
    ) {
        let nowDate = Date()
        self.id = id
        self.name = name
        self.emoji = emoji
        self.createdAt = nowDate
        self.lastAccessedAt = nowDate
    }

    /// Moves a tab onto another one, like a list: dragged down it goes after the target, dragged up before it.
    func moveTab(_ moved: Tab, onto target: Tab) {
        guard moved.id != target.id else { return }
        renumber(TabReordering.reordered(displayedTabs().map(\.id), moving: moved.id, onto: target.id))
    }

    /// Puts a tab right after another one (a duplicated tab next to its original).
    func placeTab(_ tab: Tab, after target: Tab) {
        guard tab.id != target.id else { return }
        renumber(TabReordering.inserted(displayedTabs().map(\.id), inserting: tab.id, after: target.id))
    }

    /// The tabs in the order the sidebar shows them, so tabs sharing an order are seen in the same places.
    private func displayedTabs() -> [Tab] {
        tabs.sorted { $0.order > $1.order }
    }

    /// Gives the tabs, in display order, distinct orders (highest first).
    private func renumber(_ orderedIDs: [UUID]) {
        let tabsByID = Dictionary(tabs.map { ($0.id, $0) }) { first, _ in first }
        for (index, id) in orderedIDs.enumerated() {
            tabsByID[id]?.order = orderedIDs.count - index
        }
    }
}

/// Reordering of a section's tabs, in display order.
enum TabReordering {
    /// `ids` with `moving` placed at `target`'s position: after it when moving
    /// down, before it when moving up.
    static func reordered(_ ids: [UUID], moving: UUID, onto target: UUID) -> [UUID] {
        guard moving != target, let targetIndex = ids.firstIndex(of: target) else { return ids }
        var result = ids
        if let movingIndex = result.firstIndex(of: moving) {
            result.remove(at: movingIndex)
        }
        result.insert(moving, at: min(targetIndex, result.count))
        return result
    }

    /// `ids` with `inserting` placed right after `target` (taken out of its
    /// previous place if it was already there).
    static func inserted(_ ids: [UUID], inserting: UUID, after target: UUID) -> [UUID] {
        guard inserting != target else { return ids }
        var result = ids.filter { $0 != inserting }
        guard let targetIndex = result.firstIndex(of: target) else { return ids }
        result.insert(inserting, at: targetIndex + 1)
        return result
    }
}
