import Foundation
import SwiftData

struct LegacyTabEntry {
    let id: UUID
    let type: TabType
    let order: Int
}

enum LegacyTabConversion {
    /// New orders (highest shows first) that put favourite and pinned tabs after the normal ones; empty when none exist.
    static func ordersAfterConversion(_ entries: [LegacyTabEntry]) -> [UUID: Int] {
        guard entries.contains(where: { $0.type != .normal }) else { return [:] }
        let rank: [TabType: Int] = [.normal: 0, .fav: 1, .pinned: 2]
        let sorted = entries.sorted { lhs, rhs in
            if lhs.type != rhs.type { return rank[lhs.type, default: 0] < rank[rhs.type, default: 0] }
            if lhs.order != rhs.order { return lhs.order > rhs.order }
            return lhs.id.uuidString < rhs.id.uuidString
        }
        return Dictionary(uniqueKeysWithValues: sorted.enumerated().map { ($0.element.id, sorted.count - $0.offset) })
    }

    /// Turns every favourite and pinned tab of every space into a normal tab and saves once.
    @MainActor
    static func convertStoredTabs(in context: ModelContext) {
        guard let containers = try? context.fetch(FetchDescriptor<TabContainer>()) else { return }
        var changed = false
        for container in containers {
            let entries = container.tabs.map { LegacyTabEntry(id: $0.id, type: $0.type, order: $0.order) }
            let orders = ordersAfterConversion(entries)
            guard !orders.isEmpty else { continue }
            for tab in container.tabs {
                tab.order = orders[tab.id] ?? tab.order
                tab.type = .normal
                tab.savedURL = nil
            }
            changed = true
        }
        if changed { try? context.save() }
    }
}
