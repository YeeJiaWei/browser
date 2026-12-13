import Foundation
@testable import Ora
import Testing

@MainActor
struct MCPProtocolHandlerTests {
    private func makeHandler(ended: @escaping (String) -> Void = { _ in }) -> MCPProtocolHandler {
        MCPProtocolHandler(
            version: "1.0",
            callTool: { name, _, session in ["content": [["type": "text", "text": "\(name) \(session)"]]] },
            endSession: ended
        )
    }

    private func post(_ json: String, session: String? = nil) -> HTTPRequest {
        var headers: [String: String] = [:]
        if let session { headers["mcp-session-id"] = session }
        return HTTPRequest(method: "POST", target: "/mcp", headers: headers, body: Data(json.utf8))
    }

    private func object(_ response: HTTPResponse) -> [String: Any] {
        (try? JSONSerialization.jsonObject(with: response.body)) as? [String: Any] ?? [:]
    }

    private func initialize(_ handler: MCPProtocolHandler) async -> String {
        let body = #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}"#
        let response = await handler.handle(post(body))
        return response.headers[MCPProtocolHandler.sessionHeader] ?? ""
    }

    @Test func initializeGivesASessionAndTheToolCapability() async {
        let handler = makeHandler()
        let body = #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}"#
        let response = await handler.handle(post(body))
        let result = object(response)["result"] as? [String: Any]
        #expect(response.status == 200)
        #expect(response.headers[MCPProtocolHandler.sessionHeader]?.isEmpty == false)
        #expect(result?["protocolVersion"] as? String == "2025-06-18")
        #expect((result?["capabilities"] as? [String: Any])?["tools"] != nil)
    }

    @Test func laterRequestsNeedAKnownSession() async {
        let handler = makeHandler()
        let ping = #"{"jsonrpc":"2.0","id":2,"method":"ping"}"#
        #expect(await handler.handle(post(ping)).status == 400)
        #expect(await handler.handle(post(ping, session: "nope")).status == 404)
        let session = await initialize(handler)
        #expect(await handler.handle(post(ping, session: session)).status == 200)
    }

    @Test func notificationsAnswer202WithNoBody() async {
        let handler = makeHandler()
        let session = await initialize(handler)
        let response = await handler.handle(post(#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#, session: session))
        #expect(response.status == 202)
        #expect(response.body.isEmpty)
    }

    @Test func unknownMethodsAnswerMethodNotFound() async {
        let handler = makeHandler()
        let session = await initialize(handler)
        let response = await handler.handle(post(#"{"jsonrpc":"2.0","id":3,"method":"resources/list"}"#, session: session))
        #expect((object(response)["error"] as? [String: Any])?["code"] as? Int == -32601)
    }

    @Test func toolsListAndToolsCallReachTheTools() async {
        let handler = makeHandler()
        let session = await initialize(handler)
        let list = await handler.handle(post(#"{"jsonrpc":"2.0","id":4,"method":"tools/list"}"#, session: session))
        let tools = (object(list)["result"] as? [String: Any])?["tools"] as? [[String: Any]] ?? []
        #expect(tools.map { $0["name"] as? String } == [
            "spaces_list", "tabs_context", "tabs_create", "tabs_close", "navigate", "device", "read_page", "find",
            "get_page_text", "form_input", "javascript", "read_console", "read_network", "file_upload", "computer", "browser_batch"
        ])
        let callBody = #"{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"tabs_context","arguments":{}}}"#
        let call = await handler.handle(post(callBody, session: session))
        let content = (object(call)["result"] as? [String: Any])?["content"] as? [[String: Any]]
        #expect(content?.first?["text"] as? String == "tabs_context \(session)")
    }

    @Test func getAnswers405AndDeleteEndsTheSession() async {
        var ended: [String] = []
        let handler = makeHandler { ended.append($0) }
        let session = await initialize(handler)
        let get = await handler.handle(HTTPRequest(method: "GET", target: "/mcp", headers: [:], body: Data()))
        #expect(get.status == 405)
        let delete = HTTPRequest(method: "DELETE", target: "/mcp", headers: ["mcp-session-id": session], body: Data())
        #expect(await handler.handle(delete).status == 200)
        #expect(ended == [session])
        #expect(await handler.handle(post(#"{"jsonrpc":"2.0","id":6,"method":"ping"}"#, session: session)).status == 404)
    }

    @Test func badJSONIsAParseError() async {
        let response = await makeHandler().handle(post("not json"))
        #expect(response.status == 400)
        #expect((object(response)["error"] as? [String: Any])?["code"] as? Int == -32700)
    }
}
