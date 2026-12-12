import Foundation
@testable import Ora
import Testing

struct MCPRequestGuardTests {
    private let token = String(repeating: "ab", count: 32)
    private var requestGuard: MCPRequestGuard {
        MCPRequestGuard(token: token, port: 47810)
    }

    private func request(_ headers: [String: String]) -> HTTPRequest {
        HTTPRequest(method: "POST", target: "/mcp", headers: headers, body: Data())
    }

    @Test func acceptsTheTokenOnBothLoopbackHostNames() {
        for host in ["127.0.0.1:47810", "localhost:47810", "LOCALHOST:47810"] {
            #expect(requestGuard.rejection(for: request(["host": host, "authorization": "Bearer \(token)"])) == nil)
        }
    }

    @Test func refusesAMissingOrWrongToken() {
        #expect(requestGuard.rejection(for: request(["host": "127.0.0.1:47810"]))?.status == 401)
        let wrong = request(["host": "127.0.0.1:47810", "authorization": "Bearer \(token.dropLast())0"])
        #expect(requestGuard.rejection(for: wrong)?.status == 401)
        let basic = request(["host": "127.0.0.1:47810", "authorization": "Basic \(token)"])
        #expect(requestGuard.rejection(for: basic)?.status == 401)
    }

    @Test func refusesAnotherHostOrPort() {
        for host in ["evil.test:47810", "127.0.0.1:47811", "127.0.0.1", "0.0.0.0:47810"] {
            let other = request(["host": host, "authorization": "Bearer \(token)"])
            #expect(requestGuard.rejection(for: other)?.status == 403)
        }
        #expect(requestGuard.rejection(for: request(["authorization": "Bearer \(token)"]))?.status == 403)
    }

    @Test func refusesAnyOriginHeader() {
        let fromPage = request([
            "host": "127.0.0.1:47810",
            "authorization": "Bearer \(token)",
            "origin": "http://127.0.0.1:47810"
        ])
        #expect(requestGuard.rejection(for: fromPage)?.status == 403)
    }

    @Test func constantTimeCompareMatchesOnlyEqualStrings() {
        #expect(MCPRequestGuard.constantTimeEquals("abc", "abc"))
        #expect(!MCPRequestGuard.constantTimeEquals("abc", "abd"))
        #expect(!MCPRequestGuard.constantTimeEquals("abc", "abcd"))
        #expect(MCPRequestGuard.constantTimeEquals("", ""))
    }

    @Test func tokensAreSixtyFourHexCharactersAndRandom() {
        let first = ServerInfoFile.makeToken()
        #expect(ServerInfoFile.isValidToken(first))
        #expect(first != ServerInfoFile.makeToken())
        #expect(!ServerInfoFile.isValidToken("xyz"))
    }
}
