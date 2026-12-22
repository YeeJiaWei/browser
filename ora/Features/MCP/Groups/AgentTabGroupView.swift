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
        VStack(spacing: 2) {
            AgentTabGroupHeader(
                group: group,
                tabCount: tabs.count,
                onClose: closeGroup
            )
            if !tabs.isEmpty {
                VStack(spacing: 2) {
                    ForEach(tabs) { tab in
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
                .padding(.leading, 6)
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(groupColor)
                        .frame(width: 2)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private var groupColor: Color {
        AgentGroupPalette.color(at: group.colorIndex)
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
