import SwiftUI

struct ImportDataButton: View {
    @EnvironmentObject var tabManager: TabManager
    @EnvironmentObject var historyManager: HistoryManager
    @EnvironmentObject var downloadManager: DownloadManager
    @EnvironmentObject var privacyMode: PrivacyMode

    func importArc() {
        if let root = getRoot() {
            let result = inspectItems(root)

            for space in result.cleanSpaces {
                let container =
                    tabManager
                        .createContainer(
                            name: space.title ?? "Unknown",
                            emoji: space.emoji ?? "💀"
                        )
                for tab in result.cleanTabs where space.containerIDs
                    .contains(
                        tab.parentID
                    )
                {
                    if let url = URL(
                        string: tab.urlString
                    ) {
                        _ =
                            tabManager
                                .addTab(
                                    title: tab.title,
                                    url: url,
                                    container: container,
                                    historyManager: historyManager,
                                    downloadManager: downloadManager,
                                    isPrivate: privacyMode.isPrivate
                                )
                    }
                }
            }
        }
    }

    var body: some View {
        Menu("Import Data") {
            Button("Arc") {
                importArc()
            }
            Button("Safari") {
                // importSafari()
            }
            Button("Chrome") {
                // importChrome()
            }
            Divider()
            Button("Sessions…") {
                NotificationCenter.default.post(name: .importSessions, object: NSApp.keyWindow)
            }
        }
    }
}
