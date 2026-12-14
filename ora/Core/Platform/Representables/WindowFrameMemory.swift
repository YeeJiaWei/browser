import AppKit
import SwiftUI

// Keeps the size and position of the last browser window and gives them to the next one.
@MainActor
enum BrowserWindowFrame {
    private static let frameName = "ora.browserWindow"
    private static var observers: [ObjectIdentifier: [NSObjectProtocol]] = [:]

    // Gives a new browser window the saved frame, then saves its frame each time it moves or resizes.
    static func track(_ window: NSWindow) {
        let id = ObjectIdentifier(window)
        guard observers[id] == nil else { return }
        let isFirstWindow = !NSApp.windows.contains { $0 !== window && $0.isVisible && observers[ObjectIdentifier($0)] != nil }
        observers[id] = []

        // Waits one turn so the frame SwiftUI sets on a new window does not replace the saved one.
        DispatchQueue.main.async {
            guard observers[id] != nil else { return }
            if isFirstWindow { window.setFrameUsingName(frameName) }
            let center = NotificationCenter.default
            let save: @Sendable (Notification) -> Void = { _ in
                MainActor.assumeIsolated { saveFrame(of: window) }
            }
            let close: @Sendable (Notification) -> Void = { _ in
                MainActor.assumeIsolated { stopTracking(window) }
            }
            observers[id] = [
                center.addObserver(forName: NSWindow.didMoveNotification, object: window, queue: .main, using: save),
                center.addObserver(forName: NSWindow.didResizeNotification, object: window, queue: .main, using: save),
                center.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main, using: close)
            ]
        }
    }

    // Saves the frame of the frontmost browser window, so it wins when Ora quits.
    static func saveFrontmost() {
        let window = NSApp.orderedWindows.first { observers[ObjectIdentifier($0)] != nil }
        if let window { saveFrame(of: window) }
    }

    private static func saveFrame(of window: NSWindow) {
        guard window.isVisible, !window.isMiniaturized, !window.styleMask.contains(.fullScreen),
              window.frame != window.screen?.frame
        else { return }
        window.saveFrame(usingName: frameName)
    }

    private static func stopTracking(_ window: NSWindow) {
        saveFrame(of: window)
        let id = ObjectIdentifier(window)
        observers[id]?.forEach(NotificationCenter.default.removeObserver)
        observers[id] = nil
    }
}

struct WindowFrameMemory: NSViewRepresentable {
    final class WatcherView: NSView {
        // Starts frame tracking for the window this view was added to.
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            MainActor.assumeIsolated { BrowserWindowFrame.track(window) }
        }
    }

    // Makes an empty view that tracks its window's frame.
    func makeNSView(context: Context) -> WatcherView {
        WatcherView()
    }

    // Has nothing to update.
    func updateNSView(_ nsView: WatcherView, context: Context) {}
}
