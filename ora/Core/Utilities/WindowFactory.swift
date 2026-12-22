import AppKit
import SwiftUI

enum WindowFactory {
    // Builds a browser window that keeps its frame, in front with focus or behind the others without it.
    static func makeMainWindow(rootView: some View, frame: NSRect, inFront: Bool) -> NSWindow {
        let window = NSWindow(
            contentRect: frame,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false

        let minimum = BrowserWindowPlacement.minimumContentSize
        let hostingController = NSHostingController(
            rootView: rootView.frame(minWidth: minimum.width, minHeight: minimum.height)
        )
        hostingController.sizingOptions = [.minSize]
        window.contentViewController = hostingController
        // Setting the controller shrinks the window to its content.
        window.setFrame(frame, display: false)
        if inFront {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        } else {
            window.orderBack(nil)
        }
        return window
    }
}
