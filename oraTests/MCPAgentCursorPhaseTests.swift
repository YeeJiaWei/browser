@testable import Ora
import Testing

struct MCPAgentCursorPhaseTests {
    @Test func isActiveForThreeSecondsAfterAnAction() {
        #expect(AgentCursorPhase.phase(secondsSinceAction: 0) == .active)
        #expect(AgentCursorPhase.phase(secondsSinceAction: 2.99) == .active)
    }

    @Test func dimsFromThreeSecondsUntilSixty() {
        #expect(AgentCursorPhase.phase(secondsSinceAction: 3) == .dimmed)
        #expect(AgentCursorPhase.phase(secondsSinceAction: 59.9) == .dimmed)
    }

    @Test func hidesSixtySecondsAfterTheLastAction() {
        #expect(AgentCursorPhase.phase(secondsSinceAction: 60) == .hidden)
        #expect(AgentCursorPhase.phase(secondsSinceAction: 600) == .hidden)
    }

    @Test func mapsPhasesToOpacity() {
        #expect(AgentCursorPhase.active.opacity == 1)
        #expect(AgentCursorPhase.dimmed.opacity == 0.35)
        #expect(AgentCursorPhase.hidden.opacity == 0)
    }

    @Test func reportsTheTimeUntilTheNextChange() {
        #expect(AgentCursorPhase.secondsUntilChange(afterSeconds: 1) == 2)
        #expect(AgentCursorPhase.secondsUntilChange(afterSeconds: 10) == 50)
        #expect(AgentCursorPhase.secondsUntilChange(afterSeconds: 60) == nil)
    }
}
