import Foundation
@testable import Ora
import SwiftData
import Testing

@MainActor
struct TabOpenedInSpaceTests {
    private let manager: TabManager

    init() throws {
        let container = try ModelConfiguration.createOraContainer(isPrivate: true)
        manager = TabManager(
            modelContainer: container,
            modelContext: ModelContext(container),
            mediaController: MediaController()
        )
    }

    @Test func aNewTabRecordsTheSpaceItWasOpenedIn() {
        let work = manager.createContainer(name: "Work", emoji: "💼")
        let tab = manager.addTab(container: work, isPrivate: true)
        #expect(tab.openedInContainerId == work.id)
    }

    @Test func aMovedTabKeepsTheSpaceItWasOpenedIn() {
        let work = manager.createContainer(name: "Work", emoji: "💼")
        let home = manager.createContainer(name: "Home", emoji: "🏠")
        let tab = manager.addTab(container: work, isPrivate: true)

        manager.moveTabToContainer(tab, toContainer: home)

        #expect(tab.container.id == home.id)
        #expect(tab.openedInContainerId == work.id)
    }
}
