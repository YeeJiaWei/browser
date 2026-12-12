import Foundation

@MainActor
enum DebugTools {
    // Tool `read_console`: console messages and exceptions from the tab's buffer.
    static func readConsole(_ context: ToolContext) async throws -> [ToolContent] {
        let id = try await ownedTabID(context)
        let lines = try BufferFilter.console(
            AgentBuffers.shared.consoleEntries(id),
            pattern: context.arguments.string("pattern"),
            onlyErrors: context.arguments.bool("only_errors") ?? false,
            limit: try limit(context)
        )
        if context.arguments.bool("clear") == true {
            AgentBuffers.shared.clearConsole(id)
        }
        return [.text(lines.isEmpty ? "No console messages." : lines.joined(separator: "\n"))]
    }

    // Tool `read_network`: network requests from the tab's buffer.
    static func readNetwork(_ context: ToolContext) async throws -> [ToolContent] {
        let id = try await ownedTabID(context)
        let lines = BufferFilter.network(
            AgentBuffers.shared.networkEntries(id),
            urlPattern: context.arguments.string("url_pattern"),
            limit: try limit(context)
        )
        if context.arguments.bool("clear") == true {
            AgentBuffers.shared.clearNetwork(id)
        }
        return [.text(lines.isEmpty ? "No network requests." : lines.joined(separator: "\n"))]
    }

    // Returns the tab_id argument after checking that this session owns the tab.
    private static func ownedTabID(_ context: ToolContext) async throws -> Int {
        let id = try context.arguments.tabID()
        let browser = try await context.windows.ensure()
        _ = try context.registry.ownedTab(id, session: context.session, in: browser)
        return id
    }

    // Reads the limit argument (default 100, 1 to 500).
    private static func limit(_ context: ToolContext) throws -> Int {
        Int(min(max(try context.arguments.optionalNumber("limit") ?? 100, 1), 500))
    }
}
