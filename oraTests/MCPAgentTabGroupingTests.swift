import Foundation
@testable import Ora
import Testing

struct MCPAgentTabGroupingTests {
    private let space = UUID()
    private let otherSpace = UUID()

    private func add(
        _ tab: UUID, session: String = "s1", label: String = "shop", space: UUID? = nil, live: Set<UUID>,
        to groups: [AgentTabGroup]
    ) -> [AgentTabGroup] {
        AgentTabGrouping.adding(
            tabID: tab, sessionID: session, label: label, containerID: space ?? self.space, liveTabIDs: live, to: groups
        )
    }

    @Test func colorIndexUsesFNV1aAndStaysInThePalette() {
        #expect(AgentTabGrouping.colorIndex(for: "a") == 4)
        #expect(AgentTabGrouping.colorIndex(for: "") == 5)
        for label in ["shop", "blog", "café", "x"] {
            #expect((0 ..< AgentTabGrouping.paletteSize).contains(AgentTabGrouping.colorIndex(for: label)))
            #expect(AgentTabGrouping.colorIndex(for: label) == AgentTabGrouping.colorIndex(for: label))
        }
    }

    @Test func tabsOfOneSessionAndSpaceShareAGroup() {
        let a = UUID(), b = UUID()
        var groups = add(a, live: [a], to: [])
        groups = add(b, live: [a, b], to: groups)
        #expect(groups.count == 1)
        #expect(groups[0].tabIDs == [a, b])
        #expect(groups[0].colorIndex == AgentTabGrouping.colorIndex(for: "shop"))
    }

    @Test func otherSessionsAndSpacesGetTheirOwnGroup() {
        let a = UUID(), b = UUID(), c = UUID()
        var groups = add(a, live: [a], to: [])
        groups = add(b, session: "s2", label: "blog", live: [a, b], to: groups)
        groups = add(c, space: otherSpace, live: [c], to: groups)
        #expect(groups.count == 3)
    }

    @Test func visibleGroupsAreNewestFirstAndDropClosedTabs() {
        let a = UUID(), b = UUID(), c = UUID()
        var groups = add(a, live: [a], to: [])
        groups = add(b, session: "s2", label: "blog", live: [a, b], to: groups)
        groups = add(c, live: [a, b, c], to: groups)
        let visible = AgentTabGrouping.visibleGroups(groups, containerID: space, liveTabIDs: [b, c])
        #expect(visible.map(\.label) == ["blog", "shop"])
        #expect(visible[1].tabIDs == [c])
        #expect(AgentTabGrouping.groupedTabIDs(visible) == [b, c])
    }

    @Test func aGroupWithNoOpenTabIsNotShownAndIsReplacedByANewOne() {
        let a = UUID(), b = UUID()
        var groups = add(a, live: [a], to: [])
        #expect(AgentTabGrouping.visibleGroups(groups, containerID: space, liveTabIDs: []).isEmpty)
        groups = add(b, live: [b], to: groups)
        #expect(groups.count == 1)
        #expect(groups[0].tabIDs == [b])
    }

    @Test func aTabInAnotherSpaceLeavesTheGroupOfTheFirstSpace() {
        let a = UUID(), b = UUID()
        var groups = add(a, live: [a, b], to: [])
        groups = add(b, live: [a, b], to: groups)
        let visible = AgentTabGrouping.visibleGroups(groups, containerID: space, liveTabIDs: [a])
        #expect(visible[0].tabIDs == [a])
        #expect(AgentTabGrouping.visibleGroups(groups, containerID: otherSpace, liveTabIDs: [b]).isEmpty)
    }

    @Test func labelOfTabNamesItsGroup() {
        let a = UUID()
        let groups = add(a, live: [a], to: [])
        #expect(AgentTabGrouping.label(ofTab: a, containerID: space, in: groups) == "shop")
        #expect(AgentTabGrouping.label(ofTab: a, containerID: otherSpace, in: groups) == nil)
    }
}
