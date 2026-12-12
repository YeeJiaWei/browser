import AppKit
import Foundation

@MainActor
struct AgentBrowser {
    let window: NSWindow
    let tabManager: TabManager
    let historyManager: HistoryManager
    let downloadManager: DownloadManager
}
