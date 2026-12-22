import Foundation
@testable import Ora
import Testing

struct NextTabChoiceTests {
    private let tabA = UUID()
    private let tabB = UUID()
    private let tabC = UUID()
    private let tabD = UUID()
    private var sidebar: [UUID] { [tabA, tabB, tabC, tabD] }

    @Test func picksTheTabBelow() {
        #expect(NextTabChoice.pick(in: sidebar, closing: tabB, skipping: []) == tabC)
    }

    @Test func picksTheTabAboveWhenTheLastTabCloses() {
        #expect(NextTabChoice.pick(in: sidebar, closing: tabD, skipping: []) == tabC)
    }

    @Test func returnsNothingForTheOnlyTab() {
        #expect(NextTabChoice.pick(in: [tabA], closing: tabA, skipping: []) == nil)
    }

    @Test func skipsATabBelowThatIsClosing() {
        #expect(NextTabChoice.pick(in: sidebar, closing: tabB, skipping: [tabC]) == tabD)
    }

    @Test func skipsAllTabsBelowAndPicksTheNearestAbove() {
        #expect(NextTabChoice.pick(in: sidebar, closing: tabC, skipping: [tabD, tabB]) == tabA)
    }

    @Test func returnsNothingWhenEveryOtherTabIsSkipped() {
        #expect(NextTabChoice.pick(in: sidebar, closing: tabA, skipping: [tabB, tabC, tabD]) == nil)
    }

    @Test func picksTheFirstOpenTabWhenTheClosedTabIsNotInTheList() {
        #expect(NextTabChoice.pick(in: [tabB, tabC], closing: tabA, skipping: [tabB]) == tabC)
    }
}

struct NextTabChoiceSidebarTests {
    private let grouped1 = UUID()
    private let grouped2 = UUID()
    private let otherGroupTab = UUID()
    private let plainA = UUID()
    private let plainB = UUID()

    private func group(_ ids: [UUID], sequence: Int) -> AgentTabGroup {
        AgentTabGroup(
            id: UUID(), sessionID: "s\(sequence)", containerID: UUID(), label: "g", colorIndex: 0,
            sequence: sequence, tabIDs: ids
        )
    }

    @Test func picksTheNextTabInTheSameGroup() {
        let groups = [group([grouped1, grouped2], sequence: 2)]
        #expect(NextTabChoice.pick(groups: groups, ungrouped: [plainA], closing: grouped1, skipping: []) == grouped2)
    }

    @Test func picksTheGroupBelowWhenTheLastTabOfAGroupCloses() {
        let groups = [group([grouped1], sequence: 2), group([otherGroupTab], sequence: 1)]
        #expect(NextTabChoice.pick(groups: groups, ungrouped: [plainA], closing: grouped1, skipping: []) == otherGroupTab)
    }

    @Test func picksAGroupedTabWhenTheOnlyUngroupedTabCloses() {
        let groups = [group([grouped1, grouped2], sequence: 1)]
        #expect(NextTabChoice.pick(groups: groups, ungrouped: [plainA], closing: plainA, skipping: []) == grouped2)
    }

    @Test func picksTheUngroupedTabBelowAnotherUngroupedTab() {
        let groups = [group([grouped1], sequence: 1)]
        #expect(NextTabChoice.pick(groups: groups, ungrouped: [plainA, plainB], closing: plainA, skipping: []) == plainB)
    }
}
