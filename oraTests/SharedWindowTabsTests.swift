import Foundation
@testable import Ora
import SwiftData
import Testing

@MainActor
struct SharedWindowTabsTests {
    private let container: ModelContainer
    private let context: ModelContext

    init() throws {
        container = try ModelConfiguration.createOraContainer(isPrivate: true)
        context = ModelContext(container)
    }

    private func makeWindow() -> TabManager {
        TabManager(modelContainer: container, modelContext: context, mediaController: MediaController())
    }

    @Test func aSecondWindowDoesNotTakeTheTabTheFirstWindowShows() {
        let first = makeWindow()
        let space = first.createContainer(name: "Work", emoji: "💼")
        let tab = first.addTab(container: space, isPrivate: true)
        first.activateTab(tab)

        let second = makeWindow()

        #expect(second.activeTab?.id != tab.id)
        #expect(second.isHostedElsewhere(tab))
        #expect(!first.isHostedElsewhere(tab))
    }

    @Test func activatingATabMovesItToThatWindow() {
        let first = makeWindow()
        let space = first.createContainer(name: "Work", emoji: "💼")
        let tab = first.addTab(container: space, isPrivate: true)
        first.activateTab(tab)
        let second = makeWindow()

        second.activateTab(tab)

        #expect(first.isHostedElsewhere(tab))
        #expect(!second.isHostedElsewhere(tab))
    }

    @Test func aClosedWindowReleasesItsTabs() {
        let first = makeWindow()
        let space = first.createContainer(name: "Work", emoji: "💼")
        let tab = first.addTab(container: space, isPrivate: true)
        first.activateTab(tab)
        let second = makeWindow()

        first.releaseHostedTabs()

        #expect(!second.isHostedElsewhere(tab))
    }

    @Test func aTabDeletedInOneWindowCanStillBeChangedInAnother() throws {
        let first = makeWindow()
        let work = first.createContainer(name: "Work", emoji: "💼")
        let home = first.createContainer(name: "Home", emoji: "🏠")
        let tab = first.addTab(container: work, isPrivate: true)
        try context.save()
        let second = makeWindow()

        context.delete(tab)
        try context.save()
        second.moveTabToContainer(tab, toContainer: home)

        let tabID = tab.id
        let stored = try context.fetch(FetchDescriptor<Tab>(predicate: #Predicate { $0.id == tabID }))
        #expect(stored.isEmpty)
    }
}
