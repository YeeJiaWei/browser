import AppKit
import os.log

private let logger = Logger(subsystem: "com.orabrowser.ora", category: "MCP")

@MainActor
final class SyntheticKeyGuard {
    static let shared = SyntheticKeyGuard()

    private var recentEvents: [NSEvent] = []
    private var monitor: Any?

    // Remembers a key event the agent sent, so WebKit's resend of it to the app is dropped.
    func track(_ event: NSEvent) {
        if monitor == nil {
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { event in
                MainActor.assumeIsolated { SyntheticKeyGuard.shared.filter(event) }
            }
        }
        recentEvents.append(event)
        if recentEvents.count > 64 {
            recentEvents.removeFirst(recentEvents.count - 64)
        }
    }

    // Drops an agent key event that the page did not handle; passes every other event on.
    private func filter(_ event: NSEvent) -> NSEvent? {
        guard recentEvents.contains(where: { $0 === event }) else { return event }
        logger.debug("Dropped WebKit's resend of an agent key event")
        return nil
    }
}
