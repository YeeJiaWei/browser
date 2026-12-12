import Foundation

@MainActor
enum NavigateTool {
    // Tool `navigate`: goes to a URL (or back, forward, reload) and waits for the load.
    static func navigate(_ context: ToolContext) async throws -> [ToolContent] {
        let id = try context.arguments.tabID()
        guard let raw = context.arguments.string("url") else {
            throw AgentError("url is required (a URL, or back, forward, reload).")
        }
        let browser = try await context.windows.ensure()
        let tab = try context.registry.ownedTab(id, session: context.session, in: browser)
        let page = try await context.registry.page(for: tab, in: browser)
        let timeout = AgentTabRegistry.loadTimeout
        let target = raw.trimmingCharacters(in: .whitespacesAndNewlines)

        let outcome: AgentLoadOutcome
        if let step = AgentHistoryStep(rawValue: target) {
            if step == .back, !page.canGoBack {
                throw AgentError("Tab \(id) has no earlier page to go back to.")
            }
            if step == .forward, !page.canGoForward {
                throw AgentError("Tab \(id) has no later page to go forward to.")
            }
            outcome = await page.perform(step, timeout: timeout)
        } else {
            let urlText = URLNormalizer.normalize(target)
            guard let url = URL(string: urlText) else { throw AgentError("\(urlText) is not a valid URL.") }
            outcome = await page.load(url, timeout: timeout)
        }

        try await Task.sleep(nanoseconds: 50_000_000)
        if tab.hasNavigationError, let error = tab.navigationError {
            let failed = tab.failedURL?.absoluteString ?? target
            throw AgentError("Could not load \(failed): \(error.localizedDescription)")
        }
        #if DEBUG
            await AgentRenderCheck.log(tabID: id, page: page, isActiveTab: browser.tabManager.activeTab?.id == tab.id)
        #endif
        var text = "\(outcome.url?.absoluteString ?? "")\n\(outcome.title)"
        if outcome.timedOut {
            text += "\nThe page is still loading after \(Int(timeout)) s."
        }
        return [.text(text)]
    }
}
