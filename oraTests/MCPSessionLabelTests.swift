import Foundation
@testable import Ora
import Testing

@MainActor
struct MCPSessionLabelTests {
    @Test func sanitizeStripsControlCharactersAndTrims() {
        #expect(SessionLabel.sanitize("  my\u{0}app\n ") == "myapp")
        #expect(SessionLabel.sanitize("\u{7}\t") == nil)
        #expect(SessionLabel.sanitize(nil) == nil)
    }

    @Test func sanitizeCutsToFortyCharacters() {
        let long = String(repeating: "a", count: 60)
        #expect(SessionLabel.sanitize(long)?.count == 40)
    }

    @Test func folderNameIsTheLastPathComponent() {
        #expect(SessionLabel.folderName(ofPath: "/Users/me/projects/shop") == "shop")
        #expect(SessionLabel.folderName(ofPath: "/") == nil)
        #expect(SessionLabel.folderName(ofPath: "") == nil)
    }

    @Test func headerEncodingRoundTripsNonAscii() {
        let label = "café 项目"
        let encoded = SessionLabel.encodeForHeader(label)
        #expect(encoded.allSatisfy { $0.isASCII })
        #expect(SessionLabel.decodeFromHeader(encoded) == label)
    }

    @Test func uniqueAddsTheFirstFreeNumber() {
        #expect(SessionLabel.unique("shop", among: []) == "shop")
        #expect(SessionLabel.unique("shop", among: ["shop"]) == "shop 2")
        #expect(SessionLabel.unique("shop", among: ["shop", "shop 2"]) == "shop 3")
        #expect(SessionLabel.unique("shop", among: ["other"]) == "shop")
    }

    @Test func handlerLabelsSessionsFromTheHeaderAndDeduplicates() async {
        let handler = MCPProtocolHandler(version: "1.0", callTool: { _, _, _ in [:] }, endSession: { _ in })
        let body = Data(#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"clientInfo":{"name":"claude-code"}}}"#.utf8)
        func start(label: String?) async -> String? {
            var headers: [String: String] = [:]
            if let label { headers["ora-session-label"] = label }
            let response = await handler.handle(HTTPRequest(method: "POST", target: "/mcp", headers: headers, body: body))
            return response.headers[MCPProtocolHandler.sessionHeader].flatMap { handler.sessions[$0]?.label }
        }
        #expect(await start(label: "shop") == "shop")
        #expect(await start(label: "shop") == "shop 2")
        #expect(await start(label: nil) == "claude-code")
    }
}
