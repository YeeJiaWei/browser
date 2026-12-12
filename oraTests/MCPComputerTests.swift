import Foundation
@testable import Ora
import Testing

struct MCPComputerTests {
    @Test func parsesNamedKeys() throws {
        let enter = try KeyPress.parse("Enter")
        #expect(enter.key == "Enter" && enter.keyCode == 13 && enter.text == "\r")
        #expect(try KeyPress.parse("ArrowDown").keyCode == 40)
        #expect(try KeyPress.parse("pagedown").key == "PageDown")
        #expect(try KeyPress.parse("F12").keyCode == 123)
        #expect(try KeyPress.parse("Escape").text == nil)
        #expect(throws: AgentError.self) { try KeyPress.parse("F13") }
        #expect(throws: AgentError.self) { try KeyPress.parse("Nope") }
    }

    @Test func parsesLettersDigitsAndCombos() throws {
        let letter = try KeyPress.parse("a")
        #expect(letter.key == "a" && letter.code == "KeyA" && letter.keyCode == 65 && letter.text == "a")
        let selectAll = try KeyPress.parse("cmd+a")
        #expect(selectAll.modifiers == .meta && selectAll.text == nil && selectAll.command == "selectAll")
        let shiftTab = try KeyPress.parse("shift+Tab")
        #expect(shiftTab.modifiers == .shift && shiftTab.keyCode == 9)
        #expect(try KeyPress.parse("shift+a").key == "A")
        #expect(try KeyPress.parse("7").code == "Digit7")
        #expect(try KeyPress.parse("ctrl+shift+z").command == nil)
        #expect(try KeyPress.parse("cmd+z").command == nil)
        #expect(try KeyPress.parse("ctrl++").key == "+")
        #expect(try KeyPress.parse("+").key == "+")
        #expect(throws: AgentError.self) { try KeyPress.parse("hyper+a") }
    }

    @Test func refusesTheClipboardShortcuts() throws {
        for combo in ["cmd+c", "cmd+x", "cmd+v", "ctrl+v", "cmd+shift+v", "CMD+C"] {
            #expect(throws: AgentError.self) { try KeyPress.parse(combo) }
        }
        #expect(throws: AgentError(KeyPress.clipboardRefusal)) { try KeyPress.parse("cmd+v") }
        #expect(try KeyPress.parse("c").text == "c")
    }

    @Test func modifiersParseIntoFlags() throws {
        #expect(try KeyModifiers.parse("cmd+shift") == [.meta, .shift])
        #expect(try KeyModifiers.parse("alt ctrl") == [.alt, .ctrl])
        #expect(try KeyModifiers.parse("") == [])
        #expect(throws: AgentError.self) { try KeyModifiers.parse("fn") }
        #expect(KeyModifiers([.meta, .shift]).eventFlags == [.command, .shift])
    }

    @Test func macKeyCodesGiveTheKeyAndItsCharacters() {
        #expect(MacKeyCodes.lookup(key: "a") == (0, "a"))
        #expect(MacKeyCodes.lookup(key: "Y").code == 16)
        #expect(MacKeyCodes.lookup(key: "Enter") == (36, "\r"))
        #expect(MacKeyCodes.lookup(key: "Backspace").code == 51)
        #expect(MacKeyCodes.isFunctionKey(MacKeyCodes.lookup(key: "ArrowUp").characters))
        #expect(!MacKeyCodes.isFunctionKey("a"))
        #expect(MacKeyCodes.unshifted("!") == "1")
        #expect(MacKeyCodes.lookup(key: "é").code == MacKeyCodes.unknown)
    }

    @Test func screenshotScaleKeepsCSSSizeAndThe1568Cap() {
        func size(_ width: Double, _ height: Double, _ dpr: Double, _ factor: Double) -> [Int] {
            let scale = ScreenshotScale.screenshot(width: width, height: height, dpr: dpr, factor: factor)
            let output = ScreenshotScale.outputSize(width: width, height: height, scale: scale, dpr: dpr)
            return [output.width, output.height]
        }
        #expect(size(1280, 800, 2, 1) == [1280, 800])
        #expect(size(2000, 1000, 1, 1) == [1568, 784])
        #expect(size(1280, 800, 2, 0.5) == [640, 400])
        #expect(size(390, 844, 3, 1) == [390, 844])
    }

    @Test func zoomScaleEnlargesUpToDevicePixels() {
        func size(_ width: Double, _ height: Double, _ dpr: Double) -> [Int] {
            let scale = ScreenshotScale.zoom(width: width, height: height, dpr: dpr)
            let output = ScreenshotScale.outputSize(width: width, height: height, scale: scale, dpr: dpr)
            return [output.width, output.height]
        }
        #expect(size(100, 50, 2) == [200, 100])
        #expect(size(3000, 1000, 2) == [1568, 523])
        #expect(size(100, 100, 1) == [100, 100])
    }

    @Test func numbersNeedTheExactLength() {
        #expect(ToolArguments(values: ["c": [1, 2]]).numbers("c", count: 2) == [1, 2])
        #expect(ToolArguments(values: ["c": [1]]).numbers("c", count: 2) == nil)
        #expect(ToolArguments(values: [:]).numbers("c", count: 2) == nil)
    }

    @Test @MainActor func numbersPrintLikeRust() {
        #expect(ComputerRequest.number(1146) == "1146")
        #expect(ComputerRequest.number(0.5) == "0.5")
        #expect(ComputerRequest.point(CGPoint(x: 120.4, y: 144.6)) == "(120, 145)")
    }

    @Test @MainActor func javascriptExpressionDropsTrailingSemicolons() {
        #expect(JavaScriptTool.trimmedExpression(" a + 1 ;; \n") == "a + 1")
        #expect(JavaScriptTool.trimmedExpression("x") == "x")
    }
}
