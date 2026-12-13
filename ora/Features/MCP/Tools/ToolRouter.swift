import Foundation

@MainActor
enum ToolRouter {
    typealias Handler = @MainActor (ToolContext) async throws -> [ToolContent]

    private static let handlers: [String: Handler] = [
        "spaces_list": SpaceTools.spacesList,
        "tabs_context": TabTools.tabsContext,
        "tabs_create": TabTools.tabsCreate,
        "tabs_close": TabTools.tabsClose,
        "navigate": NavigateTool.navigate,
        "device": DeviceTool.device,
        "read_page": PageTools.readPage,
        "find": PageTools.find,
        "get_page_text": PageTools.getPageText,
        "form_input": PageTools.formInput,
        "javascript": JavaScriptTool.javascript,
        "read_console": DebugTools.readConsole,
        "read_network": DebugTools.readNetwork,
        "file_upload": FileUploadTool.fileUpload,
        "computer": ComputerTool.computer
    ]

    // Runs one tool for a session and returns an MCP CallToolResult.
    static func call(
        name: String,
        arguments: [String: Any],
        session: String,
        sessionName: String
    ) async -> [String: Any] {
        let context = ToolContext(
            session: session, sessionName: sessionName, arguments: ToolArguments(values: arguments)
        )
        do {
            guard let handler = handlers[name] else { throw AgentError("Unknown tool \(name).") }
            let content = try await handler(context)
            return ["content": content.map(\.json)]
        } catch {
            return ["content": [ToolContent.text(error.localizedDescription).json], "isError": true]
        }
    }
}
