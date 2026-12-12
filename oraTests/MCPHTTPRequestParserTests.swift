import Foundation
@testable import Ora
import Testing

struct MCPHTTPRequestParserTests {
    private func bytes(_ text: String) -> Data {
        Data(text.utf8)
    }

    @Test func parsesARequestWithABody() throws {
        let raw = "POST /mcp HTTP/1.1\r\nHost: 127.0.0.1:47810\r\nContent-Length: 2\r\nX-Test: a\r\n\r\n{}"
        guard case let .request(request, consumed) = HTTPRequestParser.parse(bytes(raw)) else {
            Issue.record("expected a request")
            return
        }
        #expect(request.method == "POST")
        #expect(request.path == "/mcp")
        #expect(request.header("HOST") == "127.0.0.1:47810")
        #expect(request.header("x-test") == "a")
        #expect(request.body == bytes("{}"))
        #expect(consumed == raw.utf8.count)
    }

    @Test func waitsForTheRestOfTheHeadersAndTheBody() {
        #expect(HTTPRequestParser.parse(bytes("POST /mcp HTTP/1.1\r\nHost: x")) == .incomplete)
        let partialBody = "POST /mcp HTTP/1.1\r\nContent-Length: 10\r\n\r\n{\"a\":"
        #expect(HTTPRequestParser.parse(bytes(partialBody)) == .incomplete)
    }

    @Test func leavesAPipelinedSecondRequestInTheBuffer() {
        let first = "GET /mcp HTTP/1.1\r\nHost: a\r\n\r\n"
        let raw = first + "GET /mcp HTTP/1.1\r\nHost: b\r\n\r\n"
        guard case let .request(request, consumed) = HTTPRequestParser.parse(bytes(raw)) else {
            Issue.record("expected a request")
            return
        }
        #expect(request.header("host") == "a")
        #expect(consumed == first.utf8.count)
    }

    @Test func dropsTheQueryFromThePath() {
        guard case let .request(request, _) = HTTPRequestParser.parse(bytes("GET /mcp?x=1 HTTP/1.1\r\n\r\n")) else {
            Issue.record("expected a request")
            return
        }
        #expect(request.path == "/mcp")
    }

    @Test func refusesABodyOverTheLimit() {
        let raw = "POST /mcp HTTP/1.1\r\nContent-Length: 11\r\n\r\n"
        #expect(HTTPRequestParser.parse(bytes(raw), maxBodyBytes: 10) == .failure(
            status: 413,
            reason: "Request body is larger than 64 MB."
        ))
    }

    @Test func refusesChunkedBodiesAndBadLengths() {
        let chunked = "POST /mcp HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n"
        guard case let .failure(status, _) = HTTPRequestParser.parse(bytes(chunked)) else {
            Issue.record("expected a failure")
            return
        }
        #expect(status == 411)
        guard case let .failure(badStatus, _) = HTTPRequestParser.parse(bytes("POST /mcp HTTP/1.1\r\nContent-Length: x\r\n\r\n"))
        else {
            Issue.record("expected a failure")
            return
        }
        #expect(badStatus == 400)
    }

    @Test func refusesAMalformedRequestLine() {
        guard case let .failure(status, _) = HTTPRequestParser.parse(bytes("HELLO\r\n\r\n")) else {
            Issue.record("expected a failure")
            return
        }
        #expect(status == 400)
    }

    @Test func refusesHeadersThatNeverEnd() {
        let raw = "GET /mcp HTTP/1.1\r\nX: " + String(repeating: "a", count: HTTPRequestParser.maxHeaderBytes + 1)
        guard case let .failure(status, _) = HTTPRequestParser.parse(bytes(raw)) else {
            Issue.record("expected a failure")
            return
        }
        #expect(status == 431)
    }

    @Test func responseCarriesLengthAndConnectionHeaders() throws {
        let response = HTTPResponse.json(["a": 1]).serialized(keepAlive: false)
        let text = try #require(String(data: response, encoding: .utf8))
        #expect(text.hasPrefix("HTTP/1.1 200 OK\r\n"))
        #expect(text.contains("Content-Length: 7\r\n"))
        #expect(text.contains("Connection: close\r\n"))
        #expect(text.hasSuffix("\r\n\r\n{\"a\":1}"))
    }

    @Test func headIsCompleteBeforeAnyBodyByteArrives() {
        let raw = "POST /mcp HTTP/1.1\r\nHost: 127.0.0.1:47810\r\nContent-Length: 1000000\r\n\r\n"
        guard case let .head(head, bodyStart, bodyLength) = HTTPRequestParser.parseHead(bytes(raw)) else {
            Issue.record("expected a head")
            return
        }
        #expect(head.header("host") == "127.0.0.1:47810")
        #expect(bodyStart == raw.utf8.count)
        #expect(bodyLength == 1_000_000)
        #expect(HTTPRequestParser.parse(bytes(raw)) == .incomplete)
        #expect(HTTPRequestParser.parseHead(bytes("POST /mcp HTTP/1.1\r\nHost: x")) == .incomplete)
    }

    @Test func aHeadWithoutATokenIsRefusedBeforeItsBodyArrives() {
        let raw = "POST /mcp HTTP/1.1\r\nHost: 127.0.0.1:47810\r\nContent-Length: 1000000\r\n\r\n"
        guard case let .head(head, _, _) = HTTPRequestParser.parseHead(bytes(raw)) else {
            Issue.record("expected a head")
            return
        }
        let requestGuard = MCPRequestGuard(token: String(repeating: "ab", count: 32), port: 47810)
        #expect(requestGuard.rejection(for: head)?.status == 401)
    }

    @Test func serverRefusesTheConnectionOverTheLimit() {
        #expect(MCPServer.canAccept(openConnections: MCPServer.maxConnections - 1))
        #expect(!MCPServer.canAccept(openConnections: MCPServer.maxConnections))
        #expect(MCPServer.maxConnections == 32)
        #expect(MCPConnection.headerTimeout == 10 && MCPConnection.bodyTimeout == 120)
    }
}
