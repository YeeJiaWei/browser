import Foundation

@MainActor
enum AgentPageHooks {
    static let handlerName = "oraMcpEvents"
    static let scriptNames = ["console_hook", "network_hook"]

    private static let pagesWithScripts = NSHashTable<AnyObject>.weakObjects()

    // Adds the console and network hooks to a page once, and routes their messages to the tab's buffers.
    static func install(on page: AgentPage, pageKey: AnyObject, tabID: Int) {
        if !pagesWithScripts.contains(pageKey) {
            for name in scriptNames {
                guard let source = try? AgentScripts.source(name) else { continue }
                page.addUserScript(source, injectionTime: .documentStart, in: .page)
            }
            pagesWithScripts.add(pageKey)
        }
        page.addMessageHandler(name: handlerName, in: .page) { body in
            MainActor.assumeIsolated { AgentBuffers.shared.record(body, tabID: tabID) }
        }
    }
}
