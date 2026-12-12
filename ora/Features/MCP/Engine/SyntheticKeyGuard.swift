import AppKit
import os.log

private let logger = Logger(subsystem: "com.orabrowser.ora", category: "MCP")

@MainActor
final class SyntheticKeyGuard {
    static let shared = SyntheticKeyGuard(installsMonitor: true)

    private let installsMonitor: Bool
    private var trackedEvents: [ObjectIdentifier: NSEvent] = [:]
    private var monitor: Any?

    init(installsMonitor: Bool) {
        self.installsMonitor = installsMonitor
    }

    var trackedCount: Int {
        trackedEvents.count
    }

    // Remembers a key event the agent sent until WebKit sends it back or the lifetime ends.
    func track(_ event: NSEvent, lifetime: Duration = .seconds(2)) {
        if installsMonitor, monitor == nil {
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { event in
                MainActor.assumeIsolated { SyntheticKeyGuard.shared.filter(event) }
            }
        }
        let key = ObjectIdentifier(event)
        trackedEvents[key] = event
        Task { [weak self] in
            try? await Task.sleep(for: lifetime)
            self?.trackedEvents[key] = nil
        }
    }

    // Returns true once for a tracked event and forgets it; returns false for any other event.
    func consume(_ event: NSEvent) -> Bool {
        trackedEvents.removeValue(forKey: ObjectIdentifier(event)) != nil
    }

    // Drops an agent key event that the page did not handle; passes every other event on.
    private func filter(_ event: NSEvent) -> NSEvent? {
        guard consume(event) else { return event }
        logger.debug("Dropped WebKit's resend of an agent key event")
        return nil
    }
}
