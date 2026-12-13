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

    static var toolNames: Set<String> { Set(handlers.keys) }

    // Runs one tool for a session and returns an MCP CallToolResult.
    static func call(
        name: String,
        arguments: [String: Any],
        session: String,
        sessionName: String
    ) async -> [String: Any] {
        if name == BatchRequest.toolName {
            return await callBatch(arguments: arguments, session: session, sessionName: sessionName)
        }
        do {
            let content = try await run(name: name, arguments: arguments, session: session, sessionName: sessionName)
            return ["content": content.map(\.json)]
        } catch {
            return ["content": [ToolContent.text(error.localizedDescription).json], "isError": true]
        }
    }

    // Runs one tool handler and returns its content, or throws its error.
    private static func run(
        name: String,
        arguments: [String: Any],
        session: String,
        sessionName: String
    ) async throws -> [ToolContent] {
        let context = ToolContext(
            session: session, sessionName: sessionName, arguments: ToolArguments(values: arguments)
        )
        guard let handler = handlers[name] else { throw AgentError("Unknown tool \(name).") }
        return try await handler(context)
    }

    // Runs browser_batch: every action goes through the same path as a single call.
    private static func callBatch(arguments: [String: Any], session: String, sessionName: String) async -> [String: Any] {
        do {
            let request = try BatchRequest.parse(ToolArguments(values: arguments), knownTools: toolNames)
            let outcome = await BatchRunner.run(request) { name, actionArguments in
                try await run(name: name, arguments: actionArguments, session: session, sessionName: sessionName)
            }
            var result: [String: Any] = ["content": outcome.content.map(\.json)]
            if outcome.isError { result["isError"] = true }
            return result
        } catch {
            return ["content": [ToolContent.text(error.localizedDescription).json], "isError": true]
        }
    }
}
