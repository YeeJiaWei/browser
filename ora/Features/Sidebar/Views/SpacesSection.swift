import SwiftData
import SwiftUI

struct SpacesSection: View {
    @Environment(\.theme) private var theme
    @EnvironmentObject var tabManager: TabManager
    @EnvironmentObject var dialogManager: DialogManager
    @Query(sort: \TabContainer.createdAt) var containers: [TabContainer]

    @State private var hoveredContainerId: UUID?

    // Lists the spaces under the tab list, with the button that creates one.
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("Spaces")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)
                Spacer()
                NewContainerButton()
                    .help("New Space")
            }
            .padding(.leading, 6)

            ForEach(containers) { container in
                spaceRow(for: container)
            }
        }
        .padding(.top, 6)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(theme.border)
                .frame(height: 0.5)
        }
    }

    // Draws one space; a click makes it the space that new tabs open in.
    private func spaceRow(for container: TabContainer) -> some View {
        let isActive = tabManager.activeContainer?.id == container.id
        let isHovered = hoveredContainerId == container.id

        return Button {
            withAnimation(.easeOut(duration: 0.1)) {
                tabManager.activateContainer(container)
            }
        } label: {
            HStack(spacing: 8) {
                SpaceAvatar(container: container, size: 16)
                Text(container.name)
                    .font(.system(size: 12))
                    .foregroundColor(theme.foreground)
                    .lineLimit(1)
                Spacer()
                Text("\(container.tabs.count)")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 6)
            .frame(height: 26)
            .background(
                isActive
                    ? theme.invertedSolidWindowBackgroundColor.opacity(0.15)
                    : isHovered ? theme.invertedSolidWindowBackgroundColor.opacity(0.1) : .clear,
                in: .rect(cornerRadius: 6)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hoveredContainerId = $0 ? container.id : nil }
        .contextMenu {
            Button("Edit Container") {
                dialogManager.show { id in
                    EditContainerModal(
                        container: container,
                        dismiss: { dialogManager.dismiss(id: id) }
                    )
                    .environmentObject(tabManager)
                }
            }
            Button("Import Sessions…") {
                ImportSessionsPresenter.present(
                    dialogManager: dialogManager,
                    containers: containers,
                    preselected: container
                )
            }
            Button("Delete Container") {
                dialogManager.confirm(
                    title: "Delete \"\(container.name)\"?",
                    message: "All tabs in this space will be permanently removed.",
                    icon: .spaceCards,
                    confirmLabel: "Delete",
                    variant: .destructive
                ) {
                    tabManager.deleteContainer(container)
                }
            }
            .disabled(containers.count == 1) // disabled to avoid crashes
        }
    }
}
