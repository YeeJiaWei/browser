import Foundation

@MainActor
enum ToolRouter {
    // Runs one tool for a session and returns an MCP CallToolResult.
    static func call(name: String, arguments: [String: Any], session: String) async -> [String: Any] {
        let context = ToolContext(session: session, arguments: ToolArguments(values: arguments))
        do {
            let content: [ToolContent]
            switch name {
            case "spaces_list": content = try await SpaceTools.spacesList(context)
            case "tabs_context": content = try await TabTools.tabsContext(context)
            case "tabs_create": content = try await TabTools.tabsCreate(context)
            case "tabs_close": content = try await TabTools.tabsClose(context)
            case "navigate": content = try await NavigateTool.navigate(context)
            default: throw AgentError("Unknown tool \(name).")
            }
            return ["content": content.map(\.json)]
        } catch {
            return ["content": [ToolContent.text(error.localizedDescription).json], "isError": true]
        }
    }
}
