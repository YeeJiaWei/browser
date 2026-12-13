import SwiftUI

struct AgentTabGroupView: View {
    let group: AgentTabGroup
    let tabs: [Tab]
    let availableContainers: [TabContainer]
    let onSelect: (Tab) -> Void
    let onClose: (Tab) -> Void
    let onDuplicate: (Tab) -> Void
    let onMoveToContainer: (Tab, TabContainer) -> Void

    @EnvironmentObject var tabManager: TabManager
    @EnvironmentObject var dialogManager: DialogManager

    var body: some View {
        VStack(spacing: 4) {
            AgentTabGroupHeader(
                group: group,
                tabCount: tabs.count,
                onToggle: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        AgentTabGroupStore.shared.toggleCollapsed(group.id)
                    }
                },
                onClose: closeGroup
            )
            if !shownTabs.isEmpty {
                HStack(alignment: .top, spacing: 6) {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(AgentGroupPalette.color(at: group.colorIndex))
                        .frame(width: 2)
                        .padding(.leading, 11)
                    VStack(spacing: 8) {
                        ForEach(shownTabs) { tab in
                            TabItem(
                                tab: tab,
                                isSelected: tabManager.isActive(tab),
                                isDragging: false,
                                onTap: { onSelect(tab) },
                                onClose: { onClose(tab) },
                                onDuplicate: { onDuplicate(tab) },
                                onMoveToContainer: { onMoveToContainer(tab, $0) },
                                availableContainers: availableContainers
                            )
                        }
                    }
                }
            }
        }
    }

    private var shownTabs: [Tab] {
        group.isCollapsed ? tabs.filter { tabManager.isActive($0) } : tabs
    }

    // Closes every tab of the group, after a confirmation when there is more than one.
    private func closeGroup() {
        let doomed = tabs
        guard doomed.count > 1 else {
            doomed.forEach { onClose($0) }
            return
        }
        dialogManager.confirm(
            title: "Close \(doomed.count) tabs in \"\(group.label)\"?",
            message: "All tabs of this group will be closed.",
            confirmLabel: "Close Tabs",
            variant: .destructive
        ) {
            doomed.forEach { onClose($0) }
        }
    }
}
