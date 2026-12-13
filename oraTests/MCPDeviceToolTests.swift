import Foundation
@testable import Ora
import Testing

struct MCPDeviceToolTests {
    // Parses tool arguments into a device request.
    private func parse(_ values: [String: Any]) throws -> DeviceRequest? {
        try DeviceRequest.parse(ToolArguments(values: values))
    }

    @Test func iphoneAndIpadUseTheirPresetsAndDesktopLeavesTheMode() throws {
        #expect(try parse(["device": "iphone"])?.mode?.viewportSize == DeviceSize(width: 390, height: 844))
        #expect(try parse(["device": "iPad"])?.mode?.viewportSize == DeviceSize(width: 820, height: 1180))
        #expect(try parse(["device": "desktop"]) == DeviceRequest(mode: nil))
        #expect(try parse([:]) == nil)
    }

    @Test func widthAndHeightSetACustomSizeThatOrientationTurns() throws {
        let phone = try parse(["device": "iphone", "width": 400, "height": "900", "orientation": "landscape"])?.mode
        #expect(phone?.viewportSize == DeviceSize(width: 900, height: 400))
        #expect(phone?.userAgent == DevicePreset.iPhoneUserAgent)
        let desktop = try parse(["device": "desktop", "width": 1280, "height": 720])?.mode
        #expect(desktop?.preset == .responsive)
        #expect(desktop?.label == "responsive 1280x720")
        #expect(desktop?.userAgent == nil)
    }

    @Test func badArgumentsAreRefusedWithAMessage() {
        let cases: [[String: Any]] = [
            ["device": "watch"],
            ["device": 3],
            ["device": "iphone", "width": 400],
            ["device": "iphone", "width": 199, "height": 800],
            ["device": "iphone", "width": 400, "height": 4001],
            ["device": "iphone", "width": 400.5, "height": 800],
            ["device": "iphone", "orientation": "sideways"]
        ]
        for values in cases {
            #expect(throws: AgentError.self) { try parse(values) }
        }
    }

    @Test @MainActor func summaryStatesTheDeviceAndTheViewport() {
        let viewport = PageViewport(width: 390, height: 844, dpr: 1.24, scrollX: 0, scrollY: 0)
        let fit = DeviceFit(frameSize: CGSize(width: 241, height: 523), zoom: 0.6191)
        #expect(DeviceTool.summary(id: 3, mode: .preset(.iPhone), fit: fit, viewport: viewport)
            == "Tab 3 is in iphone mode: 390x844 CSS px viewport (portrait), shown at scale 0.62.")
        let desktop = PageViewport(width: 1180, height: 760, dpr: 2, scrollX: 0, scrollY: 0)
        #expect(DeviceTool.summary(id: 3, mode: nil, fit: nil, viewport: desktop)
            == "Tab 3 is in desktop mode: 1180x760 CSS px viewport.")
    }

    @Test @MainActor func tabLinesNameTheDevice() {
        let line = TabTools.tabLine(
            id: 2, owned: true, space: "Work", title: "T", url: "https://a.test/", device: "iphone 390x844"
        )
        #expect(line == "tab_id=2 owned=true space=\"Work\" device=\"iphone 390x844\" title=\"T\" url=https://a.test/")
    }

    @Test func deviceToolAndTabsCreateShareTheDeviceParameters() {
        let tools = Dictionary(uniqueKeysWithValues: ToolSchemas.all.map { ($0["name"] as? String ?? "", $0) })
        for name in ["device", "tabs_create"] {
            let schema = tools[name]?["inputSchema"] as? [String: Any] ?? [:]
            let properties = schema["properties"] as? [String: Any] ?? [:]
            #expect(Set(["device", "width", "height", "orientation"]).isSubset(of: properties.keys))
        }
        let device = tools["device"]?["inputSchema"] as? [String: Any] ?? [:]
        #expect(device["required"] as? [String] == ["tab_id", "device"])
    }

    @Test func instructionsSendTheAgentToTheDeviceToolAndForbidResizingTheWindow() {
        #expect(MCPProtocolHandler.instructions.contains("call device on the tab"))
        #expect(MCPProtocolHandler.instructions.contains("Never resize the Ora window."))
    }
}
