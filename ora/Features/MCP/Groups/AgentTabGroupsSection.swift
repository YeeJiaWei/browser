import SwiftUI

struct AgentTabGroupsSection: View {
    let container: TabContainer
    let containers: [TabContainer]
    let onSelect: (Tab) -> Void
    let onClose: (Tab) -> Void
    let onDuplicate: (Tab) -> Void
    let onMoveToContainer: (Tab, TabContainer) -> Void

    @ObservedObject private var store = AgentTabGroupStore.shared

    var body: some View {
        ForEach(store.visibleGroups(in: container)) { group in
            AgentTabGroupView(
                group: group,
                tabs: tabs(of: group),
                availableContainers: containers,
                onSelect: onSelect,
                onClose: onClose,
                onDuplicate: onDuplicate,
                onMoveToContainer: onMoveToContainer
            )
        }
    }

    // Returns the open tabs of a group in the order the session opened them.
    private func tabs(of group: AgentTabGroup) -> [Tab] {
        let byID = Dictionary(container.tabs.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return group.tabIDs.compactMap { byID[$0] }
    }
}
