import Foundation
@testable import Ora
import Testing

@MainActor
struct MCPBatchTests {
    private static let known: Set<String> = ["navigate", "computer", "find"]

    private static func parse(_ values: [String: Any]) throws -> BatchRequest {
        try BatchRequest.parse(ToolArguments(values: values), knownTools: known)
    }

    private static func actions(_ tools: [String]) -> [[String: Any]] {
        tools.map { ["tool": $0, "arguments": ["tab_id": 1]] }
    }

    private static func texts(_ outcome: BatchOutcome) -> [String] {
        outcome.content.compactMap { if case let .text(value) = $0 { value } else { nil } }
    }

    private static func image(_ tag: String) -> ToolContent {
        .image(base64: tag, mimeType: "image/png")
    }

    private final class Recorder {
        var calls: [String] = []
    }

    @Test func parseDefaultsAndMissingArguments() throws {
        let request = try Self.parse(["actions": [["tool": "navigate"]]])
        #expect(request.stopOnError)
        #expect(request.actions.count == 1)
        #expect(request.actions[0].arguments.isEmpty)
        #expect(try Self.parse(["actions": Self.actions(["find"]), "stop_on_error": false]).stopOnError == false)
    }

    @Test func parseRefusesBadSizes() {
        #expect(throws: AgentError.self) { try Self.parse([:]) }
        #expect(throws: AgentError.self) { try Self.parse(["actions": []]) }
        #expect(throws: AgentError.self) { try Self.parse(["actions": Self.actions(Array(repeating: "find", count: 26))]) }
        #expect(throws: Never.self) { try Self.parse(["actions": Self.actions(Array(repeating: "find", count: 25))]) }
    }

    @Test func parseNamesTheItemIndexAndReason() {
        let nested = AgentError("Action [2] names browser_batch. A batch cannot contain a batch.")
        #expect(throws: nested) { try Self.parse(["actions": Self.actions(["find", "browser_batch"])]) }
        let unknown = AgentError("Action [2] names an unknown tool \"nope\".")
        #expect(throws: unknown) { try Self.parse(["actions": Self.actions(["find", "nope"])]) }
        #expect(throws: AgentError.self) { try Self.parse(["actions": [["tool": "find", "arguments": "x"]]]) }
        #expect(throws: AgentError.self) { try Self.parse(["actions": ["find"]]) }
        #expect(throws: AgentError.self) { try Self.parse(["actions": [["arguments": [:]]]]) }
    }

    @Test func runsInOrderAndJoinsTextBlocks() async throws {
        let recorder = Recorder()
        let request = try Self.parse(["actions": Self.actions(["navigate", "find"])])
        let outcome = await BatchRunner.run(request) { name, _ in
            recorder.calls.append(name)
            return [.text("a"), .text("b")]
        }
        #expect(recorder.calls == ["navigate", "find"])
        #expect(Self.texts(outcome) == ["[1] navigate: a\nb", "[2] find: a\nb"])
        #expect(!outcome.isError)
    }

    @Test func stopOnErrorStopsAndListsTheRest() async throws {
        let recorder = Recorder()
        let request = try Self.parse(["actions": Self.actions(["navigate", "find", "computer", "find"])])
        let outcome = await BatchRunner.run(request) { name, _ in
            recorder.calls.append(name)
            if name == "find" { throw AgentError("no match") }
            return [.text("ok")]
        }
        #expect(recorder.calls == ["navigate", "find"])
        #expect(Self.texts(outcome) == ["[1] navigate: ok", "[2] find: ERROR no match", "Not run: [3]..[4]"])
        #expect(outcome.isError)
    }

    @Test func continueOnErrorFailsOnlyWhenEveryActionFailed() async throws {
        let mixed = try Self.parse(["actions": Self.actions(["navigate", "find"]), "stop_on_error": false])
        let partial = await BatchRunner.run(mixed) { name, _ in
            if name == "find" { throw AgentError("bad") }
            return [.text("ok")]
        }
        #expect(!partial.isError)
        #expect(Self.texts(partial) == ["[1] navigate: ok", "[2] find: ERROR bad"])
        let all = await BatchRunner.run(mixed) { _, _ in throw AgentError("bad") }
        #expect(all.isError)
        #expect(Self.texts(all).count == 2)
    }

    @Test func onlyTheLastThreeImagesAreKept() async throws {
        let request = try Self.parse(["actions": Self.actions(["computer", "computer", "computer", "computer", "computer"])])
        var shot = 0
        let outcome = await BatchRunner.run(request) { _, _ in
            shot += 1
            return [.text("t\(shot)"), Self.image("img\(shot)")]
        }
        let note = "image omitted (only the last 3 images of a batch are returned)"
        #expect(Self.texts(outcome).filter { $0.contains(note) } == ["[1] computer: \(note)", "[2] computer: \(note)"])
        let kept = outcome.content.compactMap { item -> String? in
            if case let .image(data, _) = item { data } else { nil }
        }
        #expect(kept == ["img3", "img4", "img5"])
        if case let .text(first) = outcome.content[0], case let .text(second) = outcome.content[1] {
            #expect(first == "[1] computer: t1")
            #expect(second == "[1] computer: \(note)")
        }
    }

    @Test func timeLimitBetweenActionsStopsAndSaysSo() async throws {
        let request = try Self.parse(["actions": Self.actions(["navigate", "find", "computer"])])
        var clock = Date(timeIntervalSince1970: 0)
        let outcome = await BatchRunner.run(request, timeLimit: 180, now: { clock }) { _, _ in
            clock = clock.addingTimeInterval(200)
            return [.text("ok")]
        }
        #expect(Self.texts(outcome) == ["[1] navigate: ok", "The batch time limit passed. Not run: [2]..[3]"])
    }

    @Test func notRunLineFormats() {
        #expect(BatchOutcome.notRunLine(from: nil, total: 3, stoppedByTimeLimit: false) == nil)
        #expect(BatchOutcome.notRunLine(from: 4, total: 3, stoppedByTimeLimit: false) == nil)
        #expect(BatchOutcome.notRunLine(from: 3, total: 3, stoppedByTimeLimit: false) == "Not run: [3]")
    }

    @Test func schemaAndInstructionsMentionTheBatchTool() {
        let tool = ToolSchemas.all.first { $0["name"] as? String == "browser_batch" }
        let schema = tool?["inputSchema"] as? [String: Any]
        #expect((schema?["properties"] as? [String: Any])?.keys.sorted() == ["actions", "stop_on_error"])
        #expect(MCPProtocolHandler.instructions.contains("browser_batch"))
        #expect(ToolRouter.toolNames.contains("computer"))
    }
}
