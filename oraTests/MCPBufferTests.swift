import Foundation
@testable import Ora
import Testing

struct MCPBufferTests {
    @Test func consoleBufferKeepsTheLast500() {
        var buffer = ConsoleBuffer()
        for index in 0 ..< 520 {
            buffer.apply(["type": "console", "level": "log", "text": "m\(index)"])
        }
        #expect(buffer.entries.count == ConsoleBuffer.limit)
        #expect(buffer.entries.first?.text == "m20")
        #expect(buffer.entries.last?.text == "m519")
    }

    @Test func consoleBufferIgnoresNetworkMessages() {
        var buffer = ConsoleBuffer()
        buffer.apply(["type": "request", "id": "r1", "method": "GET", "url": "u"])
        buffer.apply(["type": "console", "level": "error", "text": "Boom"])
        #expect(buffer.entries == [ConsoleEntry(level: "error", text: "Boom")])
    }

    @Test func networkBufferTracksStatusAndFailure() {
        var buffer = NetworkBuffer()
        buffer.apply(["type": "request", "id": "r1", "method": "GET", "url": "https://a.test/api", "kind": "Fetch"])
        buffer.apply(["type": "request", "id": "r2", "method": "POST", "url": "https://a.test/x", "kind": "XHR"])
        buffer.apply(["type": "response", "id": "r1", "status": 404])
        buffer.apply(["type": "failed", "id": "r2", "error": ""])
        buffer.apply(["type": "resource", "method": "GET", "url": "https://a.test/a.png", "kind": "Image", "status": 0])
        #expect(buffer.entries[0].status == 404)
        #expect(buffer.entries[0].finished)
        #expect(buffer.entries[1].failure == "failed")
        let image = NetworkEntry(method: "GET", url: "https://a.test/a.png", kind: "Image", finished: true)
        #expect(buffer.entries[2] == image)
    }

    @Test func networkBufferUpdatesTheNewestRequestWithAnID() {
        var buffer = NetworkBuffer()
        buffer.apply(["type": "request", "id": "r1", "method": "GET", "url": "https://a.test/old"])
        buffer.apply(["type": "request", "id": "r1", "method": "GET", "url": "https://a.test/new"])
        buffer.apply(["type": "response", "id": "r1", "status": 200])
        #expect(buffer.entries[0].status == nil)
        #expect(buffer.entries[1].status == 200)
    }

    @Test func networkBufferKeepsTheLast500() {
        var buffer = NetworkBuffer()
        for index in 0 ..< 501 {
            buffer.apply(["type": "request", "id": "r\(index)", "method": "GET", "url": "u"])
        }
        #expect(buffer.entries.count == ConsoleBuffer.limit)
        #expect(buffer.entries.first?.requestID == "r1")
    }

    @Test func consoleFilterByLevelPatternAndLimit() throws {
        let entries = [
            ConsoleEntry(level: "log", text: "hello"),
            ConsoleEntry(level: "error", text: "Boom 1"),
            ConsoleEntry(level: "exception", text: "boom 2"),
            ConsoleEntry(level: "warning", text: "careful")
        ]
        #expect(try BufferFilter.console(entries, pattern: nil, onlyErrors: true, limit: 100)
            == ["[error] Boom 1", "[exception] boom 2"])
        #expect(try BufferFilter.console(entries, pattern: "^boom", onlyErrors: false, limit: 100).count == 2)
        #expect(try BufferFilter.console(entries, pattern: nil, onlyErrors: false, limit: 1) == ["[warning] careful"])
        #expect(throws: AgentError.self) {
            try BufferFilter.console(entries, pattern: "(", onlyErrors: false, limit: 10)
        }
    }

    @Test func networkFilterFormatsLines() {
        let found = NetworkEntry(
            requestID: "1", method: "GET", url: "https://a.test/api", status: 404, kind: "XHR", finished: true
        )
        let failed = NetworkEntry(
            requestID: "2", method: "POST", url: "https://b.test/", failure: "Load failed", finished: true
        )
        let pending = NetworkEntry(requestID: "3", method: "GET", url: "https://a.test/slow", kind: "Fetch")
        #expect(BufferFilter.network([found, failed, pending], urlPattern: nil, limit: 100) == [
            "GET 404 XHR https://a.test/api",
            "POST - - https://b.test/ FAILED Load failed",
            "GET pending Fetch https://a.test/slow"
        ])
        #expect(BufferFilter.network([found, failed, pending], urlPattern: "a.test", limit: 1)
            == ["GET pending Fetch https://a.test/slow"])
        #expect(BufferFilter.network([], urlPattern: "x", limit: 10).isEmpty)
    }
}

struct MCPBufferLimitTests {
    private let longText = String(repeating: "a", count: 50000)

    @Test func consoleBufferCutsLongTextAndDropsUnknownLevels() {
        var buffer = ConsoleBuffer()
        buffer.apply(["type": "console", "level": "log", "text": longText])
        buffer.apply(["type": "console", "level": "bogus", "text": "x"])
        buffer.apply(["type": "console", "text": "no level"])
        #expect(buffer.entries.count == 1)
        #expect(buffer.entries[0].text.count == BufferLimits.maxFieldCharacters)
    }

    @Test func consoleBufferStaysUnderTheByteBudget() {
        var buffer = ConsoleBuffer()
        let text = String(repeating: "é", count: BufferLimits.maxFieldCharacters)
        for index in 0 ..< 400 {
            buffer.apply(["type": "console", "level": "log", "text": "\(index)" + text])
        }
        #expect(buffer.byteCount <= BufferLimits.maxBytes)
        #expect(buffer.entries.count < 400)
        #expect(buffer.entries.last?.text.hasPrefix("399") == true)
    }

    @Test func networkBufferCutsUrlAndErrorAndStaysUnderTheByteBudget() {
        var buffer = NetworkBuffer()
        buffer.apply(["type": "request", "id": "r1", "method": "GET", "url": longText, "kind": "Fetch"])
        buffer.apply(["type": "failed", "id": "r1", "error": longText])
        #expect(buffer.entries[0].url.count == BufferLimits.maxFieldCharacters)
        #expect(buffer.entries[0].failure?.count == BufferLimits.maxFieldCharacters)
        for index in 0 ..< 450 {
            buffer.apply(["type": "request", "id": "r\(index + 2)", "method": "GET", "url": longText + "é"])
        }
        #expect(buffer.byteCount <= BufferLimits.maxBytes)
        #expect(buffer.entries.count < 450)
        #expect(buffer.entries.last?.requestID == "r451")
    }

    @Test func dropCountKeepsTheNewestEntry() {
        #expect(BufferLimits.dropCount(costs: [BufferLimits.maxBytes * 2], maxEntries: 500) == 0)
        #expect(BufferLimits.dropCount(costs: [1, 1, 1], maxEntries: 2) == 1)
    }

    @MainActor
    @Test func agentBuffersDropUnknownTypes() {
        let buffers = AgentBuffers()
        buffers.record(["type": "bogus", "level": "log", "text": "x"], tabID: 1)
        buffers.record(["level": "log", "text": "x"], tabID: 1)
        buffers.record(["type": "console", "level": "log", "text": "ok"], tabID: 1)
        buffers.record(["type": "request", "id": "r", "url": "u"], tabID: 1)
        #expect(buffers.consoleEntries(1).count == 1)
        #expect(buffers.networkEntries(1).count == 1)
    }
}
