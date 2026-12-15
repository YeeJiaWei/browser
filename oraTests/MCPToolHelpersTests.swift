import Foundation
@testable import Ora
import Testing

struct MCPToolHelpersTests {
    @Test func normalizeAddsHttpsOnlyWithoutAScheme() {
        #expect(URLNormalizer.normalize("example.com") == "https://example.com")
        #expect(URLNormalizer.normalize("localhost:8000/x") == "https://localhost:8000/x")
        #expect(URLNormalizer.normalize("http://a.test") == "http://a.test")
        #expect(URLNormalizer.normalize("about:blank") == "about:blank")
        #expect(URLNormalizer.normalize("file:///tmp/a.html") == "file:///tmp/a.html")
        #expect(URLNormalizer.normalize("  ") == "about:blank")
    }

    @Test func tabIDAcceptsIntegersAndNumericStringsOnly() throws {
        #expect(try ToolArguments(values: ["tab_id": 3]).tabID() == 3)
        #expect(try ToolArguments(values: ["tab_id": "7"]).tabID() == 7)
        for bad: Any in [0, -1, 1.5, "x"] {
            #expect(throws: AgentError.self) { try ToolArguments(values: ["tab_id": bad]).tabID() }
        }
        #expect(throws: AgentError.self) { try ToolArguments(values: [:]).tabID() }
    }

    @Test func boolAcceptsStrings() {
        let arguments = ToolArguments(values: ["a": true, "b": "true", "c": "False", "d": 3])
        #expect(arguments.bool("a") == true)
        #expect(arguments.bool("b") == true)
        #expect(arguments.bool("c") == false)
        #expect(arguments.bool("e") == nil)
    }

    @Test func toolSchemasHaveUniqueNamesAndKnownRequiredProperties() {
        let tools = ToolSchemas.all
        let names = tools.compactMap { $0["name"] as? String }
        #expect(names.count == 16)
        #expect(Set(names).count == names.count)
        for tool in tools {
            let schema = tool["inputSchema"] as? [String: Any] ?? [:]
            let properties = schema["properties"] as? [String: Any] ?? [:]
            #expect(schema["type"] as? String == "object")
            for required in schema["required"] as? [String] ?? [] {
                #expect(properties[required] != nil, "\(names) requires \(required)")
            }
        }
    }

    @Test @MainActor func tabLinesNameTheSpaceAndKeepQuotesInside() {
        let line = TabTools.tabLine(id: 4, owned: true, space: "Work", title: "Say \"hi\"", url: "https://a.test/")
        #expect(line == "tab_id=4 owned=true space=\"Work\" title=\"Say 'hi'\" url=https://a.test/")
    }

    @Test @MainActor func tabLinesCarryTheSpaceIdAndIcon() {
        let spaceID = UUID()
        let line = TabTools.tabLine(
            id: 4, owned: true, space: "Work", title: "T", url: "https://a.test/",
            spaceID: spaceID, spaceIcon: "blue 💼"
        )
        #expect(line == "tab_id=4 owned=true space=\"Work\" space_id=\(spaceID.uuidString) "
            + "space_icon=\"blue 💼\" title=\"T\" url=https://a.test/")
    }

    @Test @MainActor func loadWaiterEndsAfterALoadStartsAndStops() async {
        let waiter = PageLoadWaiter()
        waiter.loadingChanged(false)
        #expect(!waiter.isFinished)
        waiter.loadingChanged(true)
        waiter.loadingChanged(false)
        #expect(await waiter.wait(timeout: 1))
    }

    @Test @MainActor func loadWaiterTimesOutWhenNoLoadStarts() async {
        #expect(await PageLoadWaiter().wait(timeout: 0.05) == false)
    }
}
