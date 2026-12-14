import Foundation

@MainActor
enum TabTools {
    // Formats one tab line for tabs_context and tabs_create.
    static func tabLine(
        id: Int, owned: Bool, space: String, title: String, url: String, group: String? = nil, device: String? = nil,
        spaceID: UUID? = nil, spaceIcon: String? = nil
    ) -> String {
        let spaceIDField = spaceID.map { "space_id=\($0.uuidString) " } ?? ""
        let iconField = spaceIcon.map { "space_icon=\"\(SpaceTools.quoted($0))\" " } ?? ""
        let groupField = group.map { "group=\"\(SpaceTools.quoted($0))\" " } ?? ""
        let deviceField = device.map { "device=\"\($0)\" " } ?? ""
        return "tab_id=\(id) owned=\(owned) space=\"\(SpaceTools.quoted(space))\" " + spaceIDField + iconField
            + groupField + deviceField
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
                let group = owned ? AgentTabGroupStore.shared.label(of: tab) : nil
                let device = owned ? ResponsiveModeStore.shared.mode(for: tab.id)?.label : nil
                let line = tabLine(
                    id: id, owned: owned, space: container.name, title: tab.title, url: url,
                    group: group, device: device,
                    spaceID: container.id, spaceIcon: SpaceIconPalette.describe(container)
                )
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
        let url = try URLNormalizer.allowedURL(context.arguments.string("url") ?? "")
        let deviceRequest = try DeviceRequest.parse(context.arguments)

        let tab = makeBackgroundTab(url: url, in: container, browser: browser)
        let id = context.registry.id(for: tab)
        context.registry.own(id, session: context.session)
        AgentTabGroupStore.shared.add(tab: tab, sessionID: context.session, label: context.sessionName)
        guard let page = context.registry.webKitPage(for: tab) else {
            throw AgentError("Ora could not create a page for the new tab.")
        }
        AgentTabHighlight.shared.start(
            tabID: id, tab: tab, colorIndex: AgentTabGrouping.colorIndex(for: context.sessionName),
            page: page, browser: browser
        )
        let waiter = page.makeLoadWaiter()
        try await context.registry.waitUntilReady(tab)
        context.registry.syncWarmTabs(browser)
        if context.arguments.bool("active") == true {
            browser.tabManager.activateTab(tab)
        }
        let outcome = await page.waitForLoad(waiter, timeout: AgentTabRegistry.loadTimeout)
        let finalURL = outcome.url?.absoluteString ?? url.absoluteString
        var text = "Created " + tabLine(
            id: id, owned: true, space: container.name, title: outcome.title, url: finalURL, group: context.sessionName,
            spaceID: container.id, spaceIcon: SpaceIconPalette.describe(container)
        )
        if outcome.timedOut {
            text += "\nThe page is still loading after \(Int(AgentTabRegistry.loadTimeout)) s."
        }
        if let deviceRequest {
            let device = try await DeviceTool.apply(deviceRequest, to: tab, id: id, registry: context.registry)
            text += "\n" + device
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

    // Orders tabs as the sidebar does, by order.
    private static func sidebarOrder(_ tabs: [Tab]) -> [Tab] {
        tabs.sorted { $0.order > $1.order }
    }
}
