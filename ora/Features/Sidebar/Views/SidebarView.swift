import AppKit
import Inject
import SwiftData
import SwiftUI

struct SidebarView: View {
    @Environment(\.theme) private var theme
    @Environment(\.window) var window: NSWindow?
    @EnvironmentObject var tabManager: TabManager
    @EnvironmentObject var historyManager: HistoryManager
    @EnvironmentObject var downloadManager: DownloadManager
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var privacyMode: PrivacyMode
    @EnvironmentObject var media: MediaController
    @EnvironmentObject var sidebarManager: SidebarManager
    @EnvironmentObject var toolbarManager: ToolbarManager

    @Query(sort: \TabContainer.createdAt) var containers: [TabContainer]
    @Query(filter: nil, sort: [.init(\History.lastAccessedAt, order: .reverse)])
    var histories: [History]

    private let columns = Array(repeating: GridItem(spacing: 10), count: 3)

    @ObserveInjection var inject

    @State private var isHoveringSidebarToggle = false

    private var shouldShowMediaWidget: Bool {
        let activeId = tabManager.activeTab?.id
        let others = media.visibleSessions.filter { session in
            guard let activeId else { return true }
            return session.tabID != activeId
        }
        return media.isVisible && !others.isEmpty
    }

    var body: some View {
        spacesContent
            .enableInjection()
    }

    // MARK: - Spaces Content

    private var spacesContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            if sidebarManager.sidebarPosition == .secondary, !toolbarManager.isToolbarHidden {
                Spacer().frame(height: 8)
            } else if appState.isFullscreen, !toolbarManager.isToolbarHidden {
                Spacer().frame(height: 8)
            } else {
                SidebarHeader()
            }
            if let container = tabManager.activeContainer ?? containers.first {
                ContainerView(
                    container: container,
                    selectedContainer: container.name,
                    containers: containers
                )
                .padding(.horizontal, 10)
                .frame(maxHeight: .infinity)
            } else {
                Spacer()
            }

            if shouldShowMediaWidget {
                GlobalMediaPlayer()
                    .environmentObject(media)
                    .padding(.horizontal, 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if !privacyMode.isPrivate {
                SpacesSection()
                    .padding(.horizontal, 10)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(
            EdgeInsets(
                top: 4,
                leading: 0,
                bottom: 10,
                trailing: 0
            )
        )
        .modifier(DoubleClickToZoomWindow())
    }
}

/// Double click on the sidebar's empty space zooms the window. The gesture
/// sits behind the content: around it, every click in the sidebar (selecting
/// a tab, a space...) waited for a possible second click, about half a second,
/// before being handled.
struct DoubleClickToZoomWindow: ViewModifier {
    @Environment(\.window) private var window: NSWindow?

    func body(content: Content) -> some View {
        content.background {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(count: 2) {
                    // The clicked window: the spaces' pages are hosted apart
                    // (`NSPageView`) and may not get the `window` environment.
                    (NSApp.currentEvent?.window ?? window)?.toggleMaximized()
                }
        }
    }
}
