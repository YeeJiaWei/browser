import AppKit
@testable import Ora
import Testing

@MainActor
struct MCPSyntheticKeyGuardTests {
    private func keyEvent() throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "a",
            charactersIgnoringModifiers: "a",
            isARepeat: false,
            keyCode: 0
        ))
    }

    @Test func tracksMoreThanSixtyFourEventsAtOnce() throws {
        let guardUnderTest = SyntheticKeyGuard(installsMonitor: false)
        let events = try (0 ..< 200).map { _ in try keyEvent() }
        for event in events { guardUnderTest.track(event) }
        #expect(guardUnderTest.trackedCount == 200)
        #expect(events.allSatisfy { guardUnderTest.consume($0) })
    }

    @Test func matchesATrackedEventOnce() throws {
        let guardUnderTest = SyntheticKeyGuard(installsMonitor: false)
        let event = try keyEvent()
        guardUnderTest.track(event)
        #expect(guardUnderTest.consume(event))
        #expect(!guardUnderTest.consume(event))
        let other = try keyEvent()
        #expect(!guardUnderTest.consume(other))
    }

    @Test func forgetsAnEventAfterItsLifetime() async throws {
        let guardUnderTest = SyntheticKeyGuard(installsMonitor: false)
        let event = try keyEvent()
        guardUnderTest.track(event, lifetime: .milliseconds(50))
        try await Task.sleep(for: .milliseconds(300))
        #expect(guardUnderTest.trackedCount == 0)
        #expect(!guardUnderTest.consume(event))
    }
}
