import Foundation
@testable import Ora
import Testing

struct NextTabChoiceTests {
    private let first = UUID()
    private let second = UUID()
    private let third = UUID()

    private func candidate(_ id: UUID, loaded: Bool, age: TimeInterval) -> NextTabChoice.Candidate {
        .init(id: id, isLoaded: loaded, lastAccessedAt: Date(timeIntervalSince1970: 1000 - age))
    }

    @Test func picksTheMostRecentLoadedTab() {
        let picked = NextTabChoice.pick(
            from: [candidate(first, loaded: true, age: 30), candidate(second, loaded: true, age: 10)],
            closing: []
        )
        #expect(picked == second)
    }

    @Test func prefersALoadedTabOverANewerUnloadedTab() {
        let picked = NextTabChoice.pick(
            from: [candidate(first, loaded: true, age: 30), candidate(second, loaded: false, age: 10)],
            closing: []
        )
        #expect(picked == first)
    }

    @Test func picksAnUnloadedTabWhenNoTabIsLoaded() {
        let picked = NextTabChoice.pick(
            from: [candidate(first, loaded: false, age: 30), candidate(second, loaded: false, age: 10)],
            closing: []
        )
        #expect(picked == second)
    }

    @Test func skipsTabsThatAreClosing() {
        let picked = NextTabChoice.pick(
            from: [
                candidate(first, loaded: true, age: 5),
                candidate(second, loaded: true, age: 10),
                candidate(third, loaded: false, age: 20)
            ],
            closing: [first, second]
        )
        #expect(picked == third)
    }

    @Test func returnsNothingWhenEveryTabIsClosing() {
        let picked = NextTabChoice.pick(from: [candidate(first, loaded: true, age: 5)], closing: [first])
        #expect(picked == nil)
    }
}
