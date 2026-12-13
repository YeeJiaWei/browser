import Foundation
@testable import Ora
import Testing

struct LegacyTabConversionTests {
    private func entry(_ type: TabType, _ order: Int) -> LegacyTabEntry {
        LegacyTabEntry(id: UUID(), type: type, order: order)
    }

    @Test func leavesNormalTabsAloneWhenNothingIsLegacy() {
        let entries = [entry(.normal, 3), entry(.normal, 1)]
        #expect(LegacyTabConversion.ordersAfterConversion(entries).isEmpty)
    }

    @Test func putsFavouriteThenPinnedTabsAfterTheNormalOnes() {
        let normal = entry(.normal, 5)
        let pinned = entry(.pinned, 9)
        let fav = entry(.fav, 2)
        let orders = LegacyTabConversion.ordersAfterConversion([pinned, fav, normal])
        #expect(orders[normal.id]! > orders[fav.id]!)
        #expect(orders[fav.id]! > orders[pinned.id]!)
    }

    @Test func keepsTheOrderInsideEachGroup() {
        let high = entry(.pinned, 7)
        let low = entry(.pinned, 2)
        let orders = LegacyTabConversion.ordersAfterConversion([low, high, entry(.normal, 1)])
        #expect(orders[high.id]! > orders[low.id]!)
    }

    @Test func givesEveryTabADistinctPositiveOrder() {
        let entries = [entry(.normal, 4), entry(.normal, 4), entry(.fav, 4), entry(.pinned, 4)]
        let orders = LegacyTabConversion.ordersAfterConversion(entries)
        #expect(Set(orders.values) == [1, 2, 3, 4])
    }

    @Test func isIdempotentOnceTheTypesAreNormal() {
        let entries = [entry(.pinned, 1), entry(.normal, 2)]
        let orders = LegacyTabConversion.ordersAfterConversion(entries)
        let converted = entries.map { LegacyTabEntry(id: $0.id, type: .normal, order: orders[$0.id]!) }
        #expect(LegacyTabConversion.ordersAfterConversion(converted).isEmpty)
    }
}
