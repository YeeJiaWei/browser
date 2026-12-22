import AppKit
import SwiftUI

struct WindowReader: NSViewRepresentable {
    @Binding var window: NSWindow?

    final class ReaderView: NSView {
        var onWindow: ((NSWindow) -> Void)?

        // Reports the window this view was added to, after the current view update.
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            DispatchQueue.main.async { [weak self, weak window] in
                guard let window, self?.window === window else { return }
                self?.onWindow?(window)
            }
        }
    }

    // Makes an empty view that reports its window whenever it enters one.
    func makeNSView(context: Context) -> ReaderView {
        let view = ReaderView()
        view.onWindow = { window = $0 }
        return view
    }

    // Has nothing to update.
    func updateNSView(_ nsView: ReaderView, context: Context) {}
}
