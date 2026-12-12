import Foundation

@MainActor
enum TabTools {
    // Formats one tab line for tabs_context and tabs_create.
    static func tabLine(id: Int, owned: Bool, space: String, title: String, url: String) -> String {
        "tab_id=\(id) owned=\(owned) space=\"\(SpaceTools.quoted(space))\" "
            + "title=\"\(SpaceTools.quoted(title))\" url=\(url)"
    }

    // Tool `tabs_context`: lists this session's tabs, then the other tabs, each with its Space.
    static func tabsContext(_ context: ToolContext) async throws -> [ToolContent] {
        let browser = try await context.windows.ensure()
        context.registry.syncWarmTabs(browser)
        var ownedLines: [String] = []
        var otherLines: [String] = []
        for container in context.registry.containers(browser) {
            for tab in sidebarOrder(container.tabs) {
                let id = context.registry.id(for: tab)
                let owned = context.registry.owns(id, session: context.session)
                let url = (tab.browserPage?.currentURL ?? tab.url).absoluteString
                let line = tabLine(id: id, owned: owned, space: container.name, title: tab.title, url: url)
                if owned { ownedLines.append(line) } else { otherLines.append(line) }
            }
        }
        if ownedLines.isEmpty {
            ownedLines.append("This session has no tabs yet. Call tabs_create.")
        }
        return [.text((ownedLines + otherLines).joined(separator: "\n"))]
    }

    // Tool `tabs_create`: opens a tab in the background (or in front with active) and waits for its load.
    static func tabsCreate(_ context: ToolContext) async throws -> [ToolContent] {
        let browser = try await context.windows.ensure()
        let containers = context.registry.containers(browser)
        let container = try context.arguments.string("space").map { try SpaceTools.resolve($0, in: containers) }
            ?? browser.tabManager.activeContainer ?? containers.first
        guard let container else { throw AgentError("Ora has no Space to open the tab in.") }
        let urlText = URLNormalizer.normalize(context.arguments.string("url") ?? "")
        guard let url = URL(string: urlText) else { throw AgentError("\(urlText) is not a valid URL.") }

        let tab = makeBackgroundTab(url: url, in: container, browser: browser)
        let id = context.registry.id(for: tab)
        context.registry.own(id, session: context.session)
        guard let page = context.registry.webKitPage(for: tab) else {
            throw AgentError("Ora could not create a page for the new tab.")
        }
        let waiter = page.makeLoadWaiter()
        try await context.registry.waitUntilReady(tab)
        context.registry.syncWarmTabs(browser)
        if context.arguments.bool("active") == true {
            browser.tabManager.activateTab(tab)
        }
        let outcome = await page.waitForLoad(waiter, timeout: AgentTabRegistry.loadTimeout)
        let finalURL = outcome.url?.absoluteString ?? urlText
        var text = "Created " + tabLine(id: id, owned: true, space: container.name, title: outcome.title, url: finalURL)
        if outcome.timedOut {
            text += "\nThe page is still loading after \(Int(AgentTabRegistry.loadTimeout)) s."
        }
        return [.text(text)]
    }

    // Tool `tabs_close`: closes a tab this session opened.
    static func tabsClose(_ context: ToolContext) async throws -> [ToolContent] {
        let id = try context.arguments.tabID()
        let browser = try await context.windows.ensure()
        let tab = try context.registry.ownedTab(id, session: context.session, in: browser)
        context.registry.forget(id)
        context.registry.syncWarmTabs(browser)
        browser.tabManager.closeTab(tab: tab, shouldTrackForRestore: false)
        return [.text("Closed tab \(id).")]
    }

    // Inserts a normal tab into a Space and starts its page, without changing the active tab.
    private static func makeBackgroundTab(url: URL, in container: TabContainer, browser: AgentBrowser) -> Tab {
        let host = url.host.map { $0.hasPrefix("www.") ? String($0.dropFirst(4)) : $0 }
        let tab = Tab(
            url: url,
            title: host ?? "New Tab",
            favicon: host.flatMap { FaviconService.shared.faviconURL(for: $0) },
            container: container,
            type: .normal,
            order: container.tabs.count + 1,
            historyManager: browser.historyManager,
            downloadManager: browser.downloadManager,
            tabManager: browser.tabManager,
            isPrivate: false
        )
        let modelContext = browser.tabManager.modelContext
        modelContext.insert(tab)
        container.tabs.append(tab)
        tab.restoreTransientState(
            historyManager: browser.historyManager,
            downloadManager: browser.downloadManager,
            tabManager: browser.tabManager,
            isPrivate: false
        )
        try? modelContext.save()
        return tab
    }

    // Orders tabs as the sidebar does: favourites, pinned, then normal, each by order.
    private static func sidebarOrder(_ tabs: [Tab]) -> [Tab] {
        let rank: [TabType: Int] = [.fav: 0, .pinned: 1, .normal: 2]
        return tabs.sorted { lhs, rhs in
            let left = rank[lhs.type] ?? 3
            let right = rank[rhs.type] ?? 3
            return left == right ? lhs.order > rhs.order : left < right
        }
    }
}
