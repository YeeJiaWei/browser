@testable import Ora
import Testing

struct MCPAgentHighlightOpacityTests {
    @Test func liveTabIsFullRightAfterAnAction() {
        #expect(AgentHighlightOpacity.value(isSessionLive: true, secondsSinceAction: 0) == 1)
        #expect(AgentHighlightOpacity.value(isSessionLive: true, secondsSinceAction: 2.9) == 1)
    }

    @Test func liveTabRestsWhenIdleAndStaysAfterAMinute() {
        #expect(AgentHighlightOpacity.value(isSessionLive: true, secondsSinceAction: 3) == 0.45)
        #expect(AgentHighlightOpacity.value(isSessionLive: true, secondsSinceAction: 600) == 0.45)
    }

    @Test func liveTabWithNoActionYetRests() {
        #expect(AgentHighlightOpacity.value(isSessionLive: true, secondsSinceAction: nil) == 0.45)
    }

    @Test func endedSessionHasNoBorder() {
        #expect(AgentHighlightOpacity.value(isSessionLive: false, secondsSinceAction: 0) == 0)
        #expect(AgentHighlightOpacity.value(isSessionLive: false, secondsSinceAction: nil) == 0)
    }
}
