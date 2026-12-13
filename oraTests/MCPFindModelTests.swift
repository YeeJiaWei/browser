import Foundation
@testable import Ora
import Testing

struct MCPFindModelTests {
    private static let candidates = [
        FindCandidate(ref: "ref_1", role: "link", name: "Home", x: 10, y: 20),
        FindCandidate(ref: "ref_2", role: "button", name: "Log in", x: 30, y: 40),
        FindCandidate(ref: "ref_3", role: "textbox", name: "Search", x: 50, y: 60)
    ]

    private static func match(_ refs: [String]) -> [FindMatch] {
        refs.map { FindMatch(ref: $0, reason: "r") }
    }

    private final class Counter {
        var model = 0
        var candidates = 0
    }

    private static func resolve(
        _ mode: FindMode, text: String, counter: Counter = Counter(),
        model: @escaping FindResolver.ModelClient
    ) async throws -> String {
        try await FindResolver.resolve(
            query: "sign in", mode: mode,
            textSearch: { text },
            candidates: { counter.candidates += 1; return candidates },
            model: { counter.model += 1; return try await model($0, $1) }
        )
    }

    @Test func autoUsesTextMatchesWithoutTheModel() async throws {
        let counter = Counter()
        let out = try await Self.resolve(.auto, text: "button \"Sign in\" [ref_9] at (1, 2)", counter: counter) { _, _ in [] }
        #expect(out == "button \"Sign in\" [ref_9] at (1, 2)")
        #expect(counter.model == 0 && counter.candidates == 0)
    }

    @Test func autoFallsBackToTheModelWhenTextFindsNothing() async throws {
        let out = try await Self.resolve(.auto, text: "") { _, _ in Self.match(["ref_2", "ref_1"]) }
        #expect(out == """
        button "Log in" [ref_2] at (30, 40)
        link "Home" [ref_1] at (10, 20)
        Matched by description with the haiku model.
        """)
    }

    @Test func textModeNeverCallsTheModel() async throws {
        let counter = Counter()
        let out = try await Self.resolve(.text, text: "", counter: counter) { _, _ in Self.match(["ref_1"]) }
        #expect(out == "No element matches \"sign in\".")
        #expect(counter.model == 0)
    }

    @Test func modelModeSkipsTheTextMatch() async throws {
        let out = try await FindResolver.resolve(
            query: "q", mode: .model,
            textSearch: { throw AgentError("text ran") },
            candidates: { Self.candidates },
            model: { _, _ in Self.match(["ref_3"]) }
        )
        #expect(out.hasPrefix("textbox \"Search\" [ref_3] at (50, 60)"))
    }

    @Test func autoFailureGivesTextResultAndNotice() async throws {
        let out = try await Self.resolve(.auto, text: "") { _, _ in throw FindModelFailure.timedOut }
        #expect(out == """
        No element matches "sign in".
        The description match was not available: the model took longer than 45 seconds to answer.
        """)
    }

    @Test func modelModeSurfacesTheFailure() async {
        let error = AgentError("The description match was not available: the claude command-line tool was not found on this Mac.")
        await #expect(throws: error) {
            _ = try await Self.resolve(.model, text: "") { _, _ in throw FindModelFailure.cliMissing }
        }
    }

    @Test func unknownRefsAndDuplicatesAreDropped() async throws {
        let out = try await Self.resolve(.auto, text: "") { _, _ in Self.match(["ref_99", "ref_2", "ref_2"]) }
        #expect(out == "button \"Log in\" [ref_2] at (30, 40)\nMatched by description with the haiku model.")
    }

    @Test func noUsableMatchSaysNoElementMatches() async throws {
        let out = try await Self.resolve(.auto, text: "") { _, _ in Self.match(["ref_99"]) }
        #expect(out == "No element matches \"sign in\".")
    }

    @Test func matchesAreCappedAtFive() {
        let many = (1 ... 8).map { FindCandidate(ref: "ref_\($0)", role: "link", x: 0, y: 0) }
        let kept = FindValidator.validate(Self.match(many.map(\.ref)), candidates: many)
        #expect(kept.map(\.ref) == ["ref_1", "ref_2", "ref_3", "ref_4", "ref_5"])
    }

    @Test func passwordValueIsNeverInThePrompt() {
        let password = FindCandidate(ref: "ref_4", role: "textbox", name: "Password", type: "password", value: "hunter2", x: 1, y: 2)
        let text = FindPrompt.userMessage(description: "d", candidates: [password])
        #expect(!text.contains("hunter2"))
        let plain = FindCandidate(ref: "ref_5", role: "textbox", name: "Email", type: "text", value: "a@b.c", x: 1, y: 2)
        #expect(FindPrompt.userMessage(description: "d", candidates: [plain]).contains("value=\"a@b.c\""))
    }

    @Test func promptShortensHrefAndValueAndCutsAtTheLimit() {
        let long = String(repeating: "x", count: 200)
        let line = FindCandidate(ref: "ref_1", role: "link", href: long, value: long, x: 0, y: 0).promptLine
        #expect(line.contains("href=\"" + String(repeating: "x", count: 80) + "\""))
        #expect(line.contains("value=\"" + String(repeating: "x", count: 40) + "\""))
        let many = (1 ... 2000).map { FindCandidate(ref: "ref_\($0)", role: "link", name: String(repeating: "n", count: 90), x: 1, y: 1) }
        let message = FindPrompt.userMessage(description: "d", candidates: many)
        #expect(message.count < FindPrompt.maxCandidateCharacters + 200)
    }

    @Test func promptKeepsTheDescriptionAndWarnsAboutInjection() {
        let message = FindPrompt.userMessage(description: "sign in", candidates: Self.candidates)
        #expect(message.hasPrefix("Description: sign in"))
        #expect(message.contains("ref_2 button \"Log in\" at (30, 40)"))
        #expect(FindPrompt.systemPrompt.contains("untrusted"))
    }

    @Test func parserReadsArrayAndObjectOutput() throws {
        let result = #"{"type":"result","is_error":false,"structured_output":{"matches":[{"ref":"ref_2","reason":"x"}]}}"#
        let object = try ClaudeOutputParser.parse(Data(result.utf8), exitStatus: 0)
        #expect(object == [FindMatch(ref: "ref_2", reason: "x")])
        let array = "[{\"type\":\"system\"},\(result)]"
        #expect(try ClaudeOutputParser.parse(Data(array.utf8), exitStatus: 0) == object)
    }

    @Test func parserMapsFailures() {
        let loggedOut = #"{"type":"result","is_error":true,"result":"Not logged in · Please run /login"}"#
        #expect(throws: FindModelFailure.notLoggedIn) { try ClaudeOutputParser.parse(Data(loggedOut.utf8), exitStatus: 1) }
        let other = #"{"type":"result","is_error":true,"result":"boom"}"#
        #expect(throws: FindModelFailure.failed) { try ClaudeOutputParser.parse(Data(other.utf8), exitStatus: 1) }
        #expect(throws: FindModelFailure.unusableOutput) { try ClaudeOutputParser.parse(Data("nope".utf8), exitStatus: 0) }
        #expect(throws: FindModelFailure.failed) { try ClaudeOutputParser.parse(Data("nope".utf8), exitStatus: 2) }
        let noOutput = #"{"type":"result","is_error":false,"result":"hi"}"#
        #expect(throws: FindModelFailure.unusableOutput) { try ClaudeOutputParser.parse(Data(noOutput.utf8), exitStatus: 0) }
    }

    @Test func locatorPrefersTheOverrideThenKnownFolders() {
        let all: (String) -> Bool = { _ in true }
        #expect(ClaudeLocator.locate(override: "/x/claude", home: "/h", isExecutable: all) == "/x/claude")
        #expect(ClaudeLocator.locate(override: nil, home: "/h", isExecutable: all) == "/h/.local/bin/claude")
        #expect(ClaudeLocator.locate(override: "", home: "/h", isExecutable: { $0 == "/usr/local/bin/claude" }) == "/usr/local/bin/claude")
        #expect(ClaudeLocator.locate(override: nil, home: "/h", isExecutable: { _ in false }) == nil)
    }

    @Test func cliArgumentsLoadNoToolsOrServers() {
        let arguments = ClaudeFindModel.arguments()
        #expect(arguments.contains("--strict-mcp-config") && arguments.contains("--safe-mode"))
        #expect(arguments.contains("--no-session-persistence"))
        let tools = arguments.firstIndex(of: "--tools")
        #expect(tools.map { arguments[$0 + 1] } == "")
    }
}
