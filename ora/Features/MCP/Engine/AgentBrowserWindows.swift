import AppKit
import os.log

private let logger = Logger(subsystem: "com.orabrowser.ora", category: "MCP")

@MainActor
final class AgentBrowserWindows {
    static let shared = AgentBrowserWindows()

    private final class Entry {
        weak var window: NSWindow?
        weak var tabManager: TabManager?
        weak var historyManager: HistoryManager?
        weak var downloadManager: DownloadManager?

        init(window: NSWindow, tabManager: TabManager, historyManager: HistoryManager, downloadManager: DownloadManager) {
            self.window = window
            self.tabManager = tabManager
            self.historyManager = historyManager
            self.downloadManager = downloadManager
        }
    }

    private var entries: [Entry] = []
    private var openingWindow: NSWindow?
    private var activeBrowserWindow: ObjectIdentifier?

    // Records a normal (non-private) window and its managers.
    func register(window: NSWindow, tabManager: TabManager, historyManager: HistoryManager, downloadManager: DownloadManager) {
        entries.removeAll { $0.window == nil || $0.window === window }
        entries.append(Entry(
            window: window,
            tabManager: tabManager,
            historyManager: historyManager,
            downloadManager: downloadManager
        ))
    }

    // Returns the browser the agent uses: the one already in use, else the frontmost normal window.
    func current() -> AgentBrowser? {
        let live = entries.compactMap(Self.browser(from:))
        if let activeBrowserWindow, let browser = live.first(where: { ObjectIdentifier($0.window) == activeBrowserWindow }) {
            return browser
        }
        let order = NSApp.orderedWindows
        let browser = live.min { lhs, rhs in
            (order.firstIndex(of: lhs.window) ?? Int.max) < (order.firstIndex(of: rhs.window) ?? Int.max)
        }
        activeBrowserWindow = browser.map { ObjectIdentifier($0.window) }
        return browser
    }

    // Returns the current browser, opening a normal window in the background when none is open.
    func ensure() async throws -> AgentBrowser {
        if let browser = current() { return browser }
        if openingWindow == nil {
            logger.info("No normal window is open; opening one in the background")
            openingWindow = BrowserWindows.shared.open(inFront: false)
        }
        defer { openingWindow = nil }
        for _ in 0 ..< 50 {
            if let browser = current() { return browser }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        throw AgentError("Ora could not open a browser window.")
    }

    // Builds a browser from an entry whose window and managers are still alive.
    private static func browser(from entry: Entry) -> AgentBrowser? {
        guard let window = entry.window,
              BrowserWindows.shared.isOpen(window),
              let tabManager = entry.tabManager,
              let historyManager = entry.historyManager,
              let downloadManager = entry.downloadManager
        else {
            return nil
        }
        return AgentBrowser(
            window: window,
            tabManager: tabManager,
            historyManager: historyManager,
            downloadManager: downloadManager
        )
    }
}
