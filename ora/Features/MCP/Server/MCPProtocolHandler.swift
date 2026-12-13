import Foundation

@MainActor
final class MCPProtocolHandler {
    nonisolated static let sessionHeader = "Mcp-Session-Id"
    nonisolated static let supportedProtocolVersions = ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"]
    nonisolated static let instructions = """
    Controls the Ora browser on this Mac. Call tabs_create to open a tab (it opens in the background \
    in the active Space, or in the Space you name), then use its tab_id with the other tools. \
    Call spaces_list to see the Spaces; each Space has its own cookies and logins. \
    For a mobile or tablet layout, call device on the tab (iphone, ipad, or a custom width and height). \
    Use browser_batch to run several steps that need no decision between them, such as click, type, key, screenshot, in one call. \
    Call find with a plain description such as "the sign in button"; if no words match, it asks a small model. \
    Never resize the Ora window.
    """

    private(set) var sessions: [String: MCPSession] = [:]
    private let version: String
    private let callTool: (String, [String: Any], String) async -> [String: Any]
    private let endSession: (String) -> Void

    init(
        version: String,
        callTool: @escaping (String, [String: Any], String) async -> [String: Any],
        endSession: @escaping (String) -> Void
    ) {
        self.version = version
        self.callTool = callTool
        self.endSession = endSession
    }

    // Answers one HTTP request to the MCP endpoint.
    func handle(_ request: HTTPRequest) async -> HTTPResponse {
        guard request.path == "/mcp" else {
            return .text("Not found. The MCP endpoint is /mcp.", status: 404)
        }
        switch request.method {
        case "POST":
            return await handlePost(request)
        case "DELETE":
            return handleDelete(request)
        default:
            return .text("Use POST to send MCP messages.", status: 405, headers: ["Allow": "POST, DELETE"])
        }
    }

    // Ends the session named in the Mcp-Session-Id header.
    private func handleDelete(_ request: HTTPRequest) -> HTTPResponse {
        guard let id = request.header(Self.sessionHeader) else {
            return .text("Missing \(Self.sessionHeader) header.", status: 400)
        }
        guard sessions.removeValue(forKey: id) != nil else {
            return .text("Unknown session.", status: 404)
        }
        endSession(id)
        return HTTPResponse(status: 200)
    }

    // Answers one JSON-RPC message sent with POST.
    private func handlePost(_ request: HTTPRequest) async -> HTTPResponse {
        guard let message = try? JSONSerialization.jsonObject(with: request.body) as? [String: Any] else {
            return .json(Self.error(id: nil, code: -32700, message: "Parse error: send one JSON-RPC object."), status: 400)
        }
        let id = message["id"]
        guard let method = message["method"] as? String else {
            return HTTPResponse(status: 202)
        }
        let params = message["params"] as? [String: Any] ?? [:]
        if method == "initialize" {
            return initialize(id: id, params: params, labelHeader: request.header(SessionLabel.header))
        }
        guard let sessionID = request.header(Self.sessionHeader) else {
            let body = Self.error(id: id, code: -32600, message: "Missing \(Self.sessionHeader) header. Call initialize first.")
            return .json(body, status: 400)
        }
        guard sessions[sessionID] != nil else {
            return .json(Self.error(id: id, code: -32600, message: "Unknown session. Call initialize again."), status: 404)
        }
        guard let id else {
            return HTTPResponse(status: 202)
        }
        switch method {
        case "ping":
            return .json(Self.result(id: id, [:]))
        case "tools/list":
            return .json(Self.result(id: id, ["tools": ToolSchemas.all]))
        case "tools/call":
            guard let name = params["name"] as? String else {
                return .json(Self.error(id: id, code: -32602, message: "tools/call needs a tool name."))
            }
            let arguments = params["arguments"] as? [String: Any] ?? [:]
            let result = await callTool(name, arguments, sessionID)
            return .json(Self.result(id: id, result))
        default:
            return .json(Self.error(id: id, code: -32601, message: "Method not found: \(method)"))
        }
    }

    // Starts a session and returns the server's capabilities.
    private func initialize(id: Any?, params: [String: Any], labelHeader: String?) -> HTTPResponse {
        let requested = params["protocolVersion"] as? String ?? ""
        let protocolVersion = Self.supportedProtocolVersions.contains(requested)
            ? requested : Self.supportedProtocolVersions[1]
        let clientInfo = params["clientInfo"] as? [String: Any]
        let clientName = clientInfo?["name"] as? String ?? "client"
        let baseLabel = SessionLabel.decodeFromHeader(labelHeader) ?? SessionLabel.sanitize(clientName) ?? "client"
        let session = MCPSession(
            id: UUID().uuidString.lowercased(),
            clientName: clientName,
            label: SessionLabel.unique(baseLabel, among: sessions.values.map(\.label)),
            createdAt: Date()
        )
        sessions[session.id] = session
        let result: [String: Any] = [
            "protocolVersion": protocolVersion,
            "capabilities": ["tools": ["listChanged": false]],
            "serverInfo": ["name": "ora", "version": version],
            "instructions": Self.instructions
        ]
        return .json(Self.result(id: id, result), headers: [Self.sessionHeader: session.id])
    }

    // Builds a JSON-RPC success response.
    static func result(id: Any?, _ result: [String: Any]) -> [String: Any] {
        ["jsonrpc": "2.0", "id": id ?? NSNull(), "result": result]
    }

    // Builds a JSON-RPC error response.
    static func error(id: Any?, code: Int, message: String) -> [String: Any] {
        ["jsonrpc": "2.0", "id": id ?? NSNull(), "error": ["code": code, "message": message]]
    }
}
