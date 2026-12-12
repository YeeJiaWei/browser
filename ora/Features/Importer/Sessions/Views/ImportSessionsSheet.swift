import AppKit
import SwiftUI

struct ImportSessionsSheet: View {
    let containers: [TabContainer]
    let dismiss: () -> Void

    @Environment(\.theme) private var theme
    @StateObject private var viewModel: ImportSessionsViewModel

    init(containers: [TabContainer], preselected: TabContainer?, dismiss: @escaping () -> Void) {
        self.containers = containers
        self.dismiss = dismiss
        _viewModel = StateObject(wrappedValue: ImportSessionsViewModel(
            containers: containers.map { (id: $0.id, name: $0.name) },
            preselectedContainerID: preselected?.id
        ))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                headerView
                fields
                Spacer(minLength: 12)
                statusView
                Spacer(minLength: 12)
                actionButtons
            }
            .frame(width: ContainerConstants.UI.newContainerDialogWidth, height: 420)
            .padding(12)
            .background(theme.popoverMutedBackground)
            .cornerRadius(11)
            .overlay {
                ConditionallyConcentricRectangle(cornerRadius: 11)
                    .stroke(theme.border, lineWidth: 0.5)
            }
        }
        .padding(3)
        .background(theme.popoverBackground)
        .cornerRadius(14)
        .shadow(color: .black.opacity(0.25), radius: 20, y: 8)
    }

    private var headerView: some View {
        VStack(alignment: .leading, spacing: 16) {
            OraIcons(icon: .spaceCards, size: .custom(48), color: theme.mutedForeground)
            Text("Import Sessions")
                .font(.system(size: 22, weight: .semibold))
                .foregroundColor(theme.foreground)
        }
        .padding(.bottom, 20)
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 14) {
            field("Import cookies from") {
                Picker("", selection: $viewModel.source) {
                    ForEach(ImportSource.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            field("Profile to copy cookies from") {
                Picker("", selection: $viewModel.selectedProfileID) {
                    Text("Choose a profile").tag(String?.none)
                    ForEach(viewModel.profiles) { Text($0.displayName).tag(String?.some($0.id)) }
                }
            }
            field("Space to import cookies into") {
                Picker("", selection: $viewModel.targetContainerID) {
                    Text("Choose a Space").tag(UUID?.none)
                    ForEach(containers) { Text("\($0.emoji) \($0.name)").tag(UUID?.some($0.id)) }
                }
            }
        }
    }

    private func field(_ label: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(theme.foreground)
            content().labelsHidden()
        }
    }

    @ViewBuilder
    private var statusView: some View {
        switch viewModel.phase {
        case .idle:
            EmptyView()
        case .importing:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Importing cookies…")
                    .font(.system(size: 13))
                    .foregroundColor(theme.mutedForeground)
            }
        case let .finished(message):
            Text(message)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(theme.foreground)
        case let .failed(error):
            VStack(alignment: .leading, spacing: 8) {
                Text(error.localizedDescription)
                    .font(.system(size: 13))
                    .foregroundColor(theme.destructive)
                    .fixedSize(horizontal: false, vertical: true)
                if error.needsFullDiskAccess {
                    OraButton(label: "Open Full Disk Access", variant: .outline, size: .sm, action: openFullDiskAccess)
                }
            }
        }
    }

    private var actionButtons: some View {
        HStack {
            OraButton(label: "Cancel", variant: .ghost, keyboardShortcut: "esc", action: dismiss)
            Spacer()
            OraButton(
                label: "Import",
                isDisabled: !viewModel.canImport,
                isLoading: viewModel.phase == .importing,
                keyboardShortcut: "return",
                action: viewModel.runImport
            )
        }
    }

    private func openFullDiskAccess() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")
        else { return }
        NSWorkspace.shared.open(url)
    }
}
