import Foundation

extension TabManager {
    // Returns the tab to show after a tab closes: its neighbour in the sidebar list that holds it.
    func nextTabAfterClosing(_ tab: Tab, closing: Set<UUID>) -> Tab? {
        let space = tab.container
        let skipping = closing.union(space.tabs.filter { isHostedElsewhere($0) }.map(\.id))
        let groups = AgentTabGroupStore.shared.visibleGroups(in: space)
        let grouped = AgentTabGrouping.groupedTabIDs(groups)
        let ungrouped = space.tabs
            .filter { $0.type == .normal && !grouped.contains($0.id) }
            .sorted { $0.order > $1.order }
            .map(\.id)
        let ownGroup = groups.first { $0.tabIDs.contains(tab.id) }?.tabIDs ?? []
        let nextID = NextTabChoice.pick(in: ownGroup, closing: tab.id, skipping: skipping)
            ?? NextTabChoice.pick(in: ungrouped, closing: tab.id, skipping: skipping)
        return space.tabs.first { $0.id == nextID }
    }
}
