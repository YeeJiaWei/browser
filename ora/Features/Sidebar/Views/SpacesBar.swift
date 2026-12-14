import SwiftData
import SwiftUI

struct SpacesBar: View {
    static let width: CGFloat = 44

    @Environment(\.theme) private var theme
    @EnvironmentObject var tabManager: TabManager
    @EnvironmentObject var dialogManager: DialogManager
    @Query(sort: \TabContainer.createdAt) var containers: [TabContainer]

    @State private var hoveredContainerId: UUID?

    var body: some View {
        VStack(spacing: 6) {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 6) {
                    ForEach(containers) { container in
                        spaceButton(for: container)
                    }
                }
                .padding(.top, 10)
            }

            Button(action: showNewSpaceDialog) {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
                    .frame(width: 32, height: 32)
                    .background(
                        hoveredContainerId == Self.newSpaceHoverId
                            ? theme.invertedSolidWindowBackgroundColor.opacity(0.1) : .clear,
                        in: .rect(cornerRadius: 8)
                    )
            }
            .buttonStyle(.plain)
            .onHover { hoveredContainerId = $0 ? Self.newSpaceHoverId : nil }
            .help("New Space")
            .padding(.bottom, 10)
        }
        .frame(width: Self.width)
        .frame(maxHeight: .infinity)
    }

    private static let newSpaceHoverId = UUID()

    // Draws one space; a click switches the window to it.
    private func spaceButton(for container: TabContainer) -> some View {
        let isActive = tabManager.activeContainer?.id == container.id
        let isHovered = hoveredContainerId == container.id

        return Button {
            withAnimation(.easeOut(duration: 0.1)) {
                tabManager.activateContainer(container)
            }
        } label: {
            Text(container.emoji)
                .font(.system(size: container.emoji == ContainerConstants.defaultEmoji ? 22 : 16))
                .frame(width: 32, height: 32)
                .grayscale(isActive || isHovered ? 0 : 0.5)
                .opacity(isActive ? 1 : 0.6)
                .background(
                    isActive
                        ? theme.invertedSolidWindowBackgroundColor.opacity(0.15)
                        : isHovered ? theme.invertedSolidWindowBackgroundColor.opacity(0.1) : .clear,
                    in: .rect(cornerRadius: 8)
                )
        }
        .buttonStyle(.plain)
        .onHover { hoveredContainerId = $0 ? container.id : nil }
        .help("\(container.name) · \(container.tabs.count) tabs")
    }

    // Opens the new space dialog in this window.
    private func showNewSpaceDialog() {
        dialogManager.show { id in
            NewContainerDialog(
                onCreate: { name, emoji in tabManager.createContainer(name: name, emoji: emoji) },
                dismiss: { dialogManager.dismiss(id: id) }
            )
        }
    }
}
