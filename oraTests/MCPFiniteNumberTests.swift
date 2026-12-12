import Foundation
@testable import Ora
import Testing

struct MCPFiniteNumberTests {
    @Test func numberRejectsNonFiniteValues() {
        let arguments = ToolArguments(values: [
            "a": "nan", "b": "inf", "c": "-Infinity", "d": "1e999", "e": Double.nan, "f": Double.infinity, "g": "2.5"
        ])
        for key in ["a", "b", "c", "d", "e", "f"] {
            #expect(arguments.number(key) == nil, "\(key)")
        }
        #expect(arguments.number("g") == 2.5)
    }

    @Test func optionalNumberThrowsOnlyForABadPresentValue() throws {
        let arguments = ToolArguments(values: ["a": "nan", "b": "inf", "c": 3, "d": "x"])
        #expect(throws: AgentError.self) { try arguments.optionalNumber("a") }
        #expect(throws: AgentError.self) { try arguments.optionalNumber("b") }
        #expect(throws: AgentError.self) { try arguments.optionalNumber("d") }
        #expect(try arguments.optionalNumber("c") == 3)
        #expect(try arguments.optionalNumber("missing") == nil)
    }

    @Test func numbersRejectsAListWithANonFiniteItem() {
        #expect(ToolArguments(values: ["r": [1, 2, Double.nan, 4]]).numbers("r", count: 4) == nil)
        #expect(ToolArguments(values: ["r": [1, 2, 3, 4]]).numbers("r", count: 4) == [1, 2, 3, 4])
    }

    @Test func zoomAreaClampsAHugeRegionToTheViewport() throws {
        let area = try ScreenshotScale.zoomArea(
            region: [-1e300, -1e300, 1e300, 1e300], viewportWidth: 800, viewportHeight: 600
        )
        #expect(area == CGRect(x: 0, y: 0, width: 800, height: 600))
        let size = ScreenshotScale.outputSize(width: area.width, height: area.height, scale: 1, dpr: 2)
        #expect(size.width == 1600 && size.height == 1200)
    }

    @Test func zoomAreaRefusesNonFiniteAndEmptyRegions() {
        for region in [[Double.nan, 0, 10, 10], [0, 0, .infinity, 10], [5, 5, 5, 20], [900, 0, 1000, 10], [0, 0, 10]] {
            #expect(throws: AgentError.self) {
                try ScreenshotScale.zoomArea(region: region, viewportWidth: 800, viewportHeight: 600)
            }
        }
    }

    @MainActor
    @Test func wheelPixelsStaysInRange() {
        #expect(WebKitInputEvents.wheelPixels(.nan) == 0)
        #expect(WebKitInputEvents.wheelPixels(.infinity) == 100_000)
        #expect(WebKitInputEvents.wheelPixels(-1e300) == -100_000)
        #expect(WebKitInputEvents.wheelPixels(-250.4) == -250)
    }
}
