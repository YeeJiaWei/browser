import SwiftData
import SwiftUI

struct URLBarSpaceButton: View {
    let tab: Tab

    @EnvironmentObject var tabManager: TabManager
    @EnvironmentObject var toastManager: ToastManager
    @Query(sort: \TabContainer.createdAt) var containers: [TabContainer]

    // Shows the tab's space; its menu moves the tab to another space and reloads it there.
    var body: some View {
        Menu {
            ForEach(containers) { container in
                Button {
                    switchSpace(to: container)
                } label: {
                    if container.id == tab.container.id {
                        Label(container.name, systemImage: "checkmark")
                    } else {
                        Text(container.name)
                    }
                }
            }
        } label: {
            SpaceAvatar(container: tab.container, size: 18)
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Space: \(tab.container.name)")
    }

    private func switchSpace(to container: TabContainer) {
        guard container.id != tab.container.id else { return }
        tabManager.switchSpace(of: tab, to: container)
        toastManager.show("Reloaded in \(container.name)", icon: .system("arrow.right.arrow.left"))
    }
}
