import Foundation

enum NextTabChoice {
    // Picks the tab to show after one closes: the next tab in the list, else the previous one.
    static func pick(in ordered: [UUID], closing closedID: UUID, skipping: Set<UUID>) -> UUID? {
        let open = { (id: UUID) in id != closedID && !skipping.contains(id) }
        guard let index = ordered.firstIndex(of: closedID) else { return ordered.first(where: open) }
        return ordered[(index + 1)...].first(where: open) ?? ordered[..<index].last(where: open)
    }

    // Picks the next tab in the closed tab's group first, then in the whole sidebar: groups above the ungrouped tabs.
    static func pick(
        groups: [AgentTabGroup],
        ungrouped: [UUID],
        closing closedID: UUID,
        skipping: Set<UUID>
    ) -> UUID? {
        let ownGroup = groups.first { $0.tabIDs.contains(closedID) }?.tabIDs ?? []
        let sidebar = groups.flatMap(\.tabIDs) + ungrouped
        return pick(in: ownGroup, closing: closedID, skipping: skipping)
            ?? pick(in: sidebar, closing: closedID, skipping: skipping)
    }
}
