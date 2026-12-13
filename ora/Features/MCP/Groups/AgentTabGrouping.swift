import Foundation

enum AgentTabGrouping {
    nonisolated static let paletteSize = 8

    // Picks a palette index from a label with FNV-1a, which gives the same index in every run.
    nonisolated static func colorIndex(for label: String) -> Int {
        var hash: UInt32 = 2_166_136_261
        for byte in label.utf8 {
            hash ^= UInt32(byte)
            hash = hash &* 16_777_619
        }
        return Int(hash % UInt32(paletteSize))
    }

    // Returns the groups of one Space with only their open tabs, newest group first, without empty groups.
    nonisolated static func visibleGroups(
        _ groups: [AgentTabGroup],
        containerID: UUID,
        liveTabIDs: Set<UUID>
    ) -> [AgentTabGroup] {
        groups
            .filter { $0.containerID == containerID }
            .compactMap { group in
                var visible = group
                visible.tabIDs = group.tabIDs.filter { liveTabIDs.contains($0) }
                return visible.tabIDs.isEmpty ? nil : visible
            }
            .sorted { $0.sequence > $1.sequence }
    }

    // Returns the ids of every tab that sits in one of the groups.
    nonisolated static func groupedTabIDs(_ groups: [AgentTabGroup]) -> Set<UUID> {
        Set(groups.flatMap(\.tabIDs))
    }

    // Returns the label of the group that holds a tab, if any.
    nonisolated static func label(ofTab tabID: UUID, containerID: UUID, in groups: [AgentTabGroup]) -> String? {
        groups.first { $0.containerID == containerID && $0.tabIDs.contains(tabID) }?.label
    }

    // Adds a tab to the group of its session and Space, making the group when it is missing or has no open tab.
    nonisolated static func adding(
        tabID: UUID,
        sessionID: String,
        label: String,
        containerID: UUID,
        liveTabIDs: Set<UUID>,
        to groups: [AgentTabGroup]
    ) -> [AgentTabGroup] {
        var result = groups.filter { group in
            group.tabIDs.contains { liveTabIDs.contains($0) } || group.containerID != containerID
        }
        if let index = result.firstIndex(where: { $0.sessionID == sessionID && $0.containerID == containerID }) {
            result[index].tabIDs = result[index].tabIDs.filter { liveTabIDs.contains($0) } + [tabID]
            return result
        }
        let next = (groups.map(\.sequence).max() ?? 0) + 1
        result.append(AgentTabGroup(
            id: UUID(),
            sessionID: sessionID,
            containerID: containerID,
            label: label,
            colorIndex: colorIndex(for: label),
            sequence: next,
            tabIDs: [tabID]
        ))
        return result
    }
}
