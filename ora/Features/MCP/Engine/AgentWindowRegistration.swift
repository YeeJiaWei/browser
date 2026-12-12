import AppKit
import SwiftUI

struct AgentWindowRegistration: NSViewRepresentable {
    let tabManager: TabManager
    let historyManager: HistoryManager
    let downloadManager: DownloadManager
    let isPrivate: Bool

    final class WindowWatcherView: NSView {
        var onWindow: ((NSWindow) -> Void)?

        // Reports the window this view was added to.
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window { onWindow?(window) }
        }
    }

    // Makes an empty view that registers its window with the MCP server.
    func makeNSView(context: Context) -> WindowWatcherView {
        let view = WindowWatcherView()
        view.onWindow = { [tabManager, historyManager, downloadManager, isPrivate] window in
            guard !isPrivate else { return }
            MainActor.assumeIsolated {
                AgentBrowserWindows.shared.register(
                    window: window,
                    tabManager: tabManager,
                    historyManager: historyManager,
                    downloadManager: downloadManager
                )
            }
        }
        return view
    }

    // Has nothing to update.
    func updateNSView(_ nsView: WindowWatcherView, context: Context) {}
}
