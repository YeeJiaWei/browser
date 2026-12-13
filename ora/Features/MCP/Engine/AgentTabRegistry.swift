import Foundation
import SwiftData

@MainActor
final class AgentTabRegistry {
    static let shared = AgentTabRegistry()
    static let loadTimeout: TimeInterval = 30

    private var nextID = 1
    private var uuidByID: [Int: UUID] = [:]
    private var idByUUID: [UUID: Int] = [:]
    private var ownerByID: [Int: String] = [:]
    private var pages: [UUID: WebKitAgentPage] = [:]
    private weak var warmTabManager: TabManager?

    // Returns the integer id of a tab, giving it one the first time.
    func id(for tab: Tab) -> Int {
        if let id = idByUUID[tab.id] { return id }
        let id = nextID
        nextID += 1
        idByUUID[tab.id] = id
        uuidByID[id] = tab.id
        return id
    }

    // Records that a session opened a tab.
    func own(_ id: Int, session: String) {
        ownerByID[id] = session
    }

    // Tells whether a session opened a tab.
    func owns(_ id: Int, session: String) -> Bool {
        ownerByID[id] == session
    }

    // Drops a tab's owner and the agent's page wrapper.
    func forget(_ id: Int) {
        ownerByID[id] = nil
        AgentBuffers.shared.removeTab(id)
        AgentCursor.shared.remove(id)
        AgentTabHighlight.shared.remove(id)
        if let uuid = uuidByID[id] {
            pages.removeValue(forKey: uuid)?.detach()
        }
    }

    // Drops every tab a session owned; the tabs stay open in Ora.
    func endSession(_ session: String) {
        for (id, owner) in ownerByID where owner == session {
            forget(id)
        }
        if let browser = AgentBrowserWindows.shared.current() {
            syncWarmTabs(browser)
        }
    }

    // Returns the Spaces of a browser, most recently used first.
    func containers(_ browser: AgentBrowser) -> [TabContainer] {
        let descriptor = FetchDescriptor<TabContainer>(sortBy: [SortDescriptor(\.lastAccessedAt, order: .reverse)])
        return (try? browser.tabManager.modelContext.fetch(descriptor)) ?? []
    }

    // Returns the tab with an integer id, or nil when it no longer exists.
    func tab(id: Int, in browser: AgentBrowser) -> Tab? {
        guard let uuid = uuidByID[id] else { return nil }
        let descriptor = FetchDescriptor<Tab>(predicate: #Predicate { $0.id == uuid })
        return (try? browser.tabManager.modelContext.fetch(descriptor))?.first { !$0.isDeleted }
    }

    // Returns a tab the session owns, or throws the message the agent sees.
    func ownedTab(_ id: Int, session: String, in browser: AgentBrowser) throws -> Tab {
        guard owns(id, session: session) else {
            throw AgentError(
                "Tab \(id) is not one of this session's tabs. Call tabs_context to list tabs, or tabs_create to open one."
            )
        }
        guard let tab = tab(id: id, in: browser) else {
            forget(id)
            syncWarmTabs(browser)
            throw AgentError("Tab \(id) was closed. Call tabs_context to list tabs, or tabs_create to open one.")
        }
        return tab
    }

    // Returns the agent page of a tab, waking a suspended tab and waiting for its first load.
    func page(for tab: Tab, in browser: AgentBrowser) async throws -> AgentPage {
        if let page = webKitPage(for: tab) { return page }
        tab.restoreTransientState(
            historyManager: tab.historyManager ?? browser.historyManager,
            downloadManager: tab.downloadManager ?? browser.downloadManager,
            tabManager: browser.tabManager,
            isPrivate: false
        )
        guard let page = webKitPage(for: tab) else {
            throw AgentError("Ora could not create a page for this tab.")
        }
        let waiter = page.makeLoadWaiter()
        try await waitUntilReady(tab)
        syncWarmTabs(browser)
        _ = await page.waitForLoad(waiter, timeout: Self.loadTimeout)
        return page
    }

    // Returns the WebKit page wrapper of a tab whose web view exists.
    func webKitPage(for tab: Tab) -> WebKitAgentPage? {
        guard let browserPage = tab.browserPage else { return nil }
        if let cached = pages[tab.id], cached.browserPage === browserPage { return cached }
        pages[tab.id]?.detach()
        let page = WebKitAgentPage(browserPage: browserPage)
        pages[tab.id] = page
        AgentPageHooks.install(on: page, pageKey: browserPage, tabID: id(for: tab))
        AgentTabHighlight.shared.reattach(tabID: id(for: tab), page: page)
        return page
    }

    // Waits until a tab's page view can be shown.
    func waitUntilReady(_ tab: Tab) async throws {
        for _ in 0 ..< 100 where !tab.isWebViewReady {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
    }

    // Keeps every owned tab attached to the browser window.
    func syncWarmTabs(_ browser: AgentBrowser) {
        if let previous = warmTabManager, previous !== browser.tabManager {
            previous.agentTabs = []
        }
        warmTabManager = browser.tabManager
        let owned = ownerByID.keys.sorted().compactMap { tab(id: $0, in: browser) }
        if owned.map(\.id) != browser.tabManager.agentTabs.map(\.id) {
            browser.tabManager.agentTabs = owned
        }
    }
}
