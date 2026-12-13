import Foundation
import os.log

private let logger = Logger(subsystem: "com.orabrowser.ora", category: "MCP")

@MainActor
final class AgentTabGroupStore: ObservableObject {
    static let shared = AgentTabGroupStore()

    @Published private(set) var groups: [AgentTabGroup] = []

    // Puts a tab the session opened into the session's group in the tab's Space.
    func add(tab: Tab, sessionID: String, label: String) {
        let liveTabIDs = Set(tab.container.tabs.map(\.id))
        groups = AgentTabGrouping.adding(
            tabID: tab.id,
            sessionID: sessionID,
            label: label,
            containerID: tab.container.id,
            liveTabIDs: liveTabIDs,
            to: groups
        )
        logger.info("Tab joined group \(label, privacy: .public)")
    }

    // Returns the groups shown in a Space.
    func visibleGroups(in container: TabContainer) -> [AgentTabGroup] {
        AgentTabGrouping.visibleGroups(groups, containerID: container.id, liveTabIDs: Set(container.tabs.map(\.id)))
    }

    // Returns the ids of the tabs that sit in a group of a Space.
    func groupedTabIDs(in container: TabContainer) -> Set<UUID> {
        AgentTabGrouping.groupedTabIDs(visibleGroups(in: container))
    }

    // Returns the label of the group that holds a tab.
    func label(of tab: Tab) -> String? {
        AgentTabGrouping.label(ofTab: tab.id, containerID: tab.container.id, in: groups)
    }

    // Collapses an open group or expands a collapsed one.
    func toggleCollapsed(_ groupID: UUID) {
        guard let index = groups.firstIndex(where: { $0.id == groupID }) else { return }
        groups[index].isCollapsed.toggle()
    }
}
