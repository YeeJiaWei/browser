import AppKit
import SwiftUI

struct WindowFrameMemory: NSViewRepresentable {
    let isPrivate: Bool

    final class WatcherView: NSView {
        var isPrivate = false

        // Starts frame tracking for the window this view was added to.
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            MainActor.assumeIsolated { BrowserWindowFrame.shared.track(window, isPrivate: isPrivate) }
        }
    }

    // Makes an empty view that tracks its window's frame.
    func makeNSView(context: Context) -> WatcherView {
        let view = WatcherView()
        view.isPrivate = isPrivate
        return view
    }

    // Has nothing to update.
    func updateNSView(_ nsView: WatcherView, context: Context) {}
}
