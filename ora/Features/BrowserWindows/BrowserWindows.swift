import AppKit
import SwiftUI

// Knows the browser windows that answer commands, and opens new ones.
@MainActor
final class BrowserWindows {
    static let shared = BrowserWindows()

    private let listening = NSHashTable<NSWindow>.weakObjects()
    private let closed = NSHashTable<NSWindow>.weakObjects()
    private var opened: [NSWindow] = []
    private var pendingLinks: [URL] = []
    private var closeObserver: NSObjectProtocol?

    private init() {
        closeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification, object: nil, queue: .main
        ) { [weak self] note in
            MainActor.assumeIsolated {
                guard let window = note.object as? NSWindow else { return }
                self?.closed.add(window)
                self?.release(window)
            }
        }
    }

    // Adds a window that is ready for commands, and gives it the links that wait for one.
    func add(_ window: NSWindow) {
        listening.add(window)
        guard !pendingLinks.isEmpty else { return }
        let links = pendingLinks
        pendingLinks = []
        bringForward(window)
        links.forEach { post($0, to: window) }
    }

    // Tells whether a window is open; macOS reports the windows of a hidden app as not visible.
    func isOpen(_ window: NSWindow) -> Bool {
        window.isVisible || window.isMiniaturized || (NSApp.isHidden && !closed.contains(window))
    }

    // Returns the open browser windows, frontmost first.
    func frontToBack() -> [NSWindow] {
        let browsers = listening.allObjects.filter(isOpen)
        let stack = NSApp.orderedWindows
        return BrowserWindowChoice.frontToBack(
            stack: stack + browsers.filter { !stack.contains($0) },
            browsers: Set(browsers),
            minimized: Set(browsers.filter(\.isMiniaturized))
        )
    }

    // Opens a normal browser window, in front with focus or behind the others without it.
    @discardableResult
    func open(inFront: Bool) -> NSWindow {
        let window = WindowFactory.makeMainWindow(
            rootView: OraRoot().environmentObject(DefaultBrowserManager.shared),
            frame: BrowserWindowFrame.shared.frameForNewWindow(),
            inFront: inFront
        )
        opened.append(window)
        return window
    }

    // Drops the content of a closed window that Ora opened, so its tabs are free and it stops listening.
    private func release(_ window: NSWindow) {
        guard let index = opened.firstIndex(where: { $0 === window }) else { return }
        opened.remove(at: index)
        // Waits one turn so the other close observers still see the content.
        DispatchQueue.main.async { window.contentViewController = nil }
    }

    // Shows a window in front of the others and activates Ora.
    func bringForward(_ window: NSWindow) {
        if NSApp.isHidden { NSApp.unhide(nil) }
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
    }

    // Opens links in the frontmost browser window, or in a new one when none is open.
    func openLinks(_ urls: [URL]) {
        if let window = frontToBack().first {
            bringForward(window)
            urls.forEach { post($0, to: window) }
            return
        }
        pendingLinks += urls
        let isOpening = opened.contains { isOpen($0) && !listening.contains($0) }
        if !isOpening { open(inFront: true) }
    }

    // Asks a browser window to open a link.
    private func post(_ url: URL, to window: NSWindow) {
        NotificationCenter.default.post(name: .openURL, object: window, userInfo: ["url": url])
    }
}
