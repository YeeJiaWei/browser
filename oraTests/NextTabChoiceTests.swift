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
