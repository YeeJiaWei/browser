import Foundation

@MainActor
enum DeviceTool {
    // Tool `device`: shows a tab as a phone, a tablet or a custom size, or leaves the mode, and waits for the reload.
    static func device(_ context: ToolContext) async throws -> [ToolContent] {
        let id = try context.arguments.tabID()
        guard let request = try DeviceRequest.parse(context.arguments) else {
            throw AgentError("device is required (iphone, ipad or desktop).")
        }
        let browser = try await context.windows.ensure()
        let tab = try context.registry.ownedTab(id, session: context.session, in: browser)
        _ = try await context.registry.page(for: tab, in: browser)
        return [.text(try await apply(request, to: tab, id: id, registry: context.registry))]
    }

    // Applies a device request to a tab, reloads it, and returns the line that states the device and viewport.
    static func apply(
        _ request: DeviceRequest, to tab: Tab, id: Int, registry: AgentTabRegistry
    ) async throws -> String {
        guard let page = registry.webKitPage(for: tab) else {
            throw AgentError("Ora could not create a page for this tab.")
        }
        let store = ResponsiveModeStore.shared
        store.set(request.mode, tabID: tab.id, page: page.browserPage)
        _ = await store.waitUntilApplied(tabID: tab.id, page: page.browserPage)
        var timedOut = false
        if let url = page.currentURL {
            let timeout = url.scheme == "about" ? 3 : AgentTabRegistry.loadTimeout
            timedOut = await page.perform(.reload, timeout: timeout).timedOut
        }
        let viewport = try await PageViewport.read(page)
        var line = summary(id: id, mode: request.mode, fit: store.fit(for: tab.id), viewport: viewport)
        if timedOut {
            line += " The page is still loading after \(Int(AgentTabRegistry.loadTimeout)) s."
        }
        return line
    }

    // Formats the result line, with the viewport the page reports.
    static func summary(id: Int, mode: ResponsiveMode?, fit: DeviceFit?, viewport: PageViewport) -> String {
        let width = ComputerRequest.number(viewport.width)
        let size = "\(width)x\(ComputerRequest.number(viewport.height)) CSS px viewport"
        guard let mode else { return "Tab \(id) is in desktop mode: \(size)." }
        let agent = mode.userAgent == nil ? "desktop user agent" : mode.orientation.rawValue
        let scale = String(format: "%.2f", Double(fit?.zoom ?? 1))
        return "Tab \(id) is in \(mode.preset.toolName) mode: \(size) (\(agent)), shown at scale \(scale)."
    }
}
