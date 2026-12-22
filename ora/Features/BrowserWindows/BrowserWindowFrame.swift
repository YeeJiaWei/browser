import AppKit

// Keeps the frame the user gave the last browser window and gives it to the next one.
@MainActor
final class BrowserWindowFrame {
    static let shared = BrowserWindowFrame(
        store: SingleInstance.isTestHost
            ? BrowserWindowFrameStore(name: "ora.browserWindow.tests")
            : BrowserWindowFrameStore()
    )

    private final class Tracking {
        weak var window: NSWindow?
        var automaticFrame: CGRect?
        var observers: [NSObjectProtocol] = []

        init(window: NSWindow) {
            self.window = window
        }
    }

    private let store: BrowserWindowFrameStore
    private var trackings: [ObjectIdentifier: Tracking] = [:]
    private var screens = NSScreen.screens.map(\.frame)
    private var screenObserver: NSObjectProtocol?

    init(store: BrowserWindowFrameStore) {
        self.store = store
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.ignoreCurrentFrames() }
        }
    }

    // Returns the frame for a window that is about to open.
    func frameForNewWindow() -> CGRect {
        frame(besides: nil)
    }

    // Places a new browser window, then remembers each frame the user gives it.
    func track(_ window: NSWindow, isPrivate: Bool) {
        let id = ObjectIdentifier(window)
        guard trackings[id]?.window == nil else { return }
        let tracking = Tracking(window: window)
        trackings[id] = tracking

        // Waits one turn so the frame SwiftUI sets on a new window does not replace this one.
        DispatchQueue.main.async { [weak self, weak window] in
            guard let self, let window, self.trackings[id] === tracking else { return }
            let keepsOwnFrame = isPrivate && !self.otherFrames(besides: window).isEmpty
            if !keepsOwnFrame, !window.styleMask.contains(.fullScreen) {
                window.setFrame(self.frame(besides: window), display: true)
            }
            tracking.automaticFrame = window.frame
            self.observe(window, tracking)
        }
    }

    // Saves the frame of the frontmost browser window, so it wins when Ora quits.
    func saveFrontmost() {
        let window = NSApp.orderedWindows.first { trackings[ObjectIdentifier($0)] != nil }
        if let window { saveFrame(of: window) }
    }

    // Saves the frame when the window moves or resizes, and stops when it closes.
    private func observe(_ window: NSWindow, _ tracking: Tracking) {
        let center = NotificationCenter.default
        tracking.observers = [NSWindow.didMoveNotification, NSWindow.didResizeNotification].map { name in
            center.addObserver(forName: name, object: window, queue: .main) { [weak self, weak window] _ in
                MainActor.assumeIsolated {
                    if let window { self?.saveFrame(of: window) }
                }
            }
        }
        tracking.observers.append(
            center.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) {
                [weak self, weak window] _ in
                MainActor.assumeIsolated {
                    if let window { self?.stopTracking(window) }
                }
            }
        )
    }

    // Remembers the window's frame unless Ora or macOS chose it.
    private func saveFrame(of window: NSWindow) {
        guard let tracking = trackings[ObjectIdentifier(window)], let screen = window.screen,
              window.isVisible, !window.isMiniaturized, !window.styleMask.contains(.fullScreen),
              window.frame != screen.frame
        else { return }
        if screens != NSScreen.screens.map(\.frame) { ignoreCurrentFrames() }
        guard window.frame != tracking.automaticFrame else { return }
        tracking.automaticFrame = nil
        store.save(window.frame, screen: screen.frame)
    }

    // Treats all frames as automatic after a display change, because macOS moves windows then.
    private func ignoreCurrentFrames() {
        screens = NSScreen.screens.map(\.frame)
        for tracking in trackings.values {
            tracking.automaticFrame = tracking.window?.frame
        }
    }

    // Saves the last frame of a closing window and forgets the window.
    private func stopTracking(_ window: NSWindow) {
        saveFrame(of: window)
        let id = ObjectIdentifier(window)
        trackings[id]?.observers.forEach(NotificationCenter.default.removeObserver)
        trackings[id] = nil
    }

    // Returns the best frame for a new window next to the browser windows that are already open.
    private func frame(besides window: NSWindow?) -> CGRect {
        BrowserWindowPlacement.frame(
            saved: store.load(),
            others: otherFrames(besides: window),
            screens: NSScreen.screens.map(\.visibleFrame)
        )
    }

    // Returns the frames of the visible browser windows other than this one.
    private func otherFrames(besides window: NSWindow?) -> [CGRect] {
        trackings.values.compactMap(\.window).filter { $0 !== window && $0.isVisible }.map(\.frame)
    }
}
