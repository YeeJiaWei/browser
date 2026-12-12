import SwiftUI

struct AgentTabStack: View {
    @EnvironmentObject var tabManager: TabManager

    // Keeps the MCP session tabs attached, hidden, while the window shows no tab.
    var body: some View {
        ZStack {
            ForEach(tabManager.agentTabs.filter { $0.browserPage != nil }, id: \.id) { tab in
                BrowserTabLayer(tab: tab, isActive: false)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .opacity(0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}
