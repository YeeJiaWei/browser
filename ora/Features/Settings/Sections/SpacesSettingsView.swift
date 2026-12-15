import AppKit
import SwiftData
import SwiftUI

// swiftlint:disable type_body_length
struct SpacesSettingsView: View {
    private enum ClearDataAction: Hashable {
        case cache(UUID)
        case cookies(UUID)
        case history(UUID)
    }

    @State private var containers: [TabContainer] = []
    @State private var isNewSpaceSheetOpen = false
    @State private var importTargetContainerId: UUID?

    @StateObject private var settings = SettingsStore.shared
    @State private var searchService = SearchEngineService()
    @State private var selectedContainerId: UUID?
    @State private var completedClearActions: Set<ClearDataAction> = []
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var toastManager: ToastManager

    private var selectedContainer: TabContainer? {
        containers.first { $0.id == selectedContainerId } ?? containers.first
    }

    var body: some View {
        HStack(spacing: 0) {
            // Left list
            VStack(spacing: 0) {
                List(selection: $selectedContainerId) {
                    ForEach(containers) { container in
                        HStack {
                            SpaceAvatar(container: container, size: 18)
                            Text(container.name)
                        }
                        .tag(container.id)
                    }
                }

                Divider()

                Button {
                    isNewSpaceSheetOpen = true
                } label: {
                    Label("New Space", systemImage: "plus")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .frame(minWidth: 200, idealWidth: 200, maxWidth: 220)

            Divider()

            // Right details
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if let container = selectedContainer {
                        SpaceIconCard(container: container, onSave: saveSpaceIcon)
                            .id(container.id)

                        SettingsCard(header: "Defaults") {
                            Grid(alignment: .leading, verticalSpacing: 12) {
                                GridRow {
                                    Text("Search Engine")
                                        .frame(width: 140, alignment: .leading)
                                    Picker(
                                        "",
                                        selection: Binding(
                                            get: {
                                                settings.defaultSearchEngineId(for: container.id)
                                            },
                                            set: { settings.setDefaultSearchEngineId($0, for: container.id) }
                                        )
                                    ) {
                                        Text("Use Global Default").tag(nil as String?)
                                        Divider()
                                        ForEach(
                                            searchService.searchEngines.filter { !$0.isAIChat },
                                            id: \.name
                                        ) { engine in
                                            Text(engine.name).tag(Optional(engine.name))
                                        }
                                    }
                                    .pickerStyle(.menu)
                                    .labelsHidden()
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }

                                GridRow {
                                    Text("AI Chat")
                                        .frame(width: 140, alignment: .leading)
                                    Picker(
                                        "",
                                        selection: Binding(
                                            get: {
                                                settings.defaultAIEngineId(for: container.id)
                                            },
                                            set: { settings.setDefaultAIEngineId($0, for: container.id) }
                                        )
                                    ) {
                                        Text("Use Global Default").tag(nil as String?)
                                        Divider()
                                        ForEach(
                                            searchService.searchEngines.filter(\.isAIChat),
                                            id: \.name
                                        ) { engine in
                                            Text(engine.name).tag(Optional(engine.name))
                                        }
                                    }
                                    .pickerStyle(.menu)
                                    .labelsHidden()
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }

                                GridRow {
                                    Text("Auto Clear Tabs")
                                        .frame(width: 140, alignment: .leading)
                                    Picker(
                                        "",
                                        selection: Binding(
                                            get: { settings.autoClearTabsAfter(for: container.id) },
                                            set: { settings.setAutoClearTabsAfter($0, for: container.id) }
                                        )
                                    ) {
                                        ForEach(AutoClearTabsAfter.allCases) { value in
                                            Text(value.rawValue).tag(value)
                                        }
                                    }
                                    .pickerStyle(.menu)
                                    .labelsHidden()
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        }

                        SettingsCard(header: "Sessions") {
                            HStack {
                                Text("Copy logins from Chrome or Safari into this space.")
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button("Import Sessions…") {
                                    importTargetContainerId = container.id
                                }
                                .buttonStyle(.bordered)
                            }
                        }

                        privacySettingsCard(for: container)

                        SettingsCard(header: "Clear Data") {
                            VStack(spacing: 8) {
                                Button(
                                    clearDataButtonTitle(
                                        for: .cache(container.id),
                                        defaultTitle: "Clear Cache",
                                        completedTitle: "Cache Cleared"
                                    )
                                ) {
                                    PrivacyService.clearCache(container) {
                                        DispatchQueue.main.async {
                                            completedClearActions.insert(.cache(container.id))
                                            toastManager.show("Cache cleared", icon: .system("trash"))
                                        }
                                    }
                                }
                                .disabled(completedClearActions.contains(.cache(container.id)))
                                .frame(maxWidth: .infinity, alignment: .leading)

                                Button(
                                    clearDataButtonTitle(
                                        for: .cookies(container.id),
                                        defaultTitle: "Clear Cookies",
                                        completedTitle: "Cookies Cleared"
                                    )
                                ) {
                                    PrivacyService.clearCookies(container) {
                                        DispatchQueue.main.async {
                                            completedClearActions.insert(.cookies(container.id))
                                            toastManager.show("Cookies cleared", icon: .system("trash"))
                                        }
                                    }
                                }
                                .disabled(completedClearActions.contains(.cookies(container.id)))
                                .frame(maxWidth: .infinity, alignment: .leading)

                                Button(
                                    clearDataButtonTitle(
                                        for: .history(container.id),
                                        defaultTitle: "Clear History",
                                        completedTitle: "History Cleared"
                                    )
                                ) {
                                    if clearHistory(for: container) {
                                        completedClearActions.insert(.history(container.id))
                                        toastManager.show("History cleared", icon: .system("trash"))
                                    }
                                }
                                .disabled(completedClearActions.contains(.history(container.id)))
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.bordered)
                        }

                    } else {
                        Text("No spaces found")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    Spacer(minLength: 0)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        }
        .onAppear {
            reloadContainers()
            if selectedContainerId == nil { selectedContainerId = containers.first?.id }
        }
        .onReceive(NotificationCenter.default.publisher(for: .spacesDidChange)) { _ in reloadContainers() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            reloadContainers()
        }
        .sheet(isPresented: $isNewSpaceSheetOpen) {
            NewContainerDialog(
                onCreate: createSpace,
                dismiss: { isNewSpaceSheetOpen = false }
            )
        }
        .sheet(item: importTargetBinding) { target in
            ImportSessionsSheet(
                containers: containers,
                preselected: containers.first { $0.id == target.id },
                dismiss: { importTargetContainerId = nil }
            )
        }
    }

    private struct ImportTarget: Identifiable {
        let id: UUID
    }

    private var importTargetBinding: Binding<ImportTarget?> {
        Binding(
            get: { importTargetContainerId.map(ImportTarget.init) },
            set: { importTargetContainerId = $0?.id }
        )
    }

    // Fetches the spaces from the store, since browser windows save them through another container.
    private func reloadContainers() {
        let descriptor = FetchDescriptor<TabContainer>(sortBy: [SortDescriptor(\.createdAt)])
        containers = (try? modelContext.fetch(descriptor)) ?? []
        if let selectedContainerId, !containers.contains(where: { $0.id == selectedContainerId }) {
            self.selectedContainerId = containers.first?.id
        }
    }

    // Saves a space's name, emoji and colour through a browser window, so its sidebar updates too.
    private func saveSpaceIcon(id: UUID, name: String, emoji: String, colorHex: String?) {
        if let browser = AgentBrowserWindows.shared.current() {
            browser.tabManager.updateSpaceIcon(id: id, name: name, emoji: emoji, colorHex: colorHex)
        } else if let container = containers.first(where: { $0.id == id }) {
            container.name = name
            container.emoji = emoji
            container.colorHex = colorHex
            try? modelContext.save()
        }
        reloadContainers()
    }

    // Creates a space without switching the browser to it, then offers to import sessions into it.
    private func createSpace(name: String, emoji: String) {
        let newId: UUID
        if let browser = AgentBrowserWindows.shared.current() {
            newId = browser.tabManager.createContainer(name: name, emoji: emoji, activate: false).id
        } else {
            let container = TabContainer(name: name, emoji: emoji)
            modelContext.insert(container)
            try? modelContext.save()
            newId = container.id
        }
        reloadContainers()
        selectedContainerId = newId
        toastManager.show("Created \(emoji) \(name)", icon: .system("checkmark.circle"))
        Task { await AdBlockService.shared.registerSpace(containerId: newId) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { importTargetContainerId = newId }
    }

    private func clearHistory(for container: TabContainer) -> Bool {
        let containerId = container.id
        let descriptor = FetchDescriptor<History>(
            predicate: #Predicate { $0.container?.id == containerId }
        )

        do {
            let histories = try modelContext.fetch(descriptor)
            for history in histories {
                modelContext.delete(history)
            }
            try modelContext.save()
            return true
        } catch {
            print("Failed to clear history for container \(container.id): \(error.localizedDescription)")
            return false
        }
    }

    private func clearDataButtonTitle(
        for action: ClearDataAction,
        defaultTitle: String,
        completedTitle: String
    ) -> String {
        completedClearActions.contains(action) ? completedTitle : defaultTitle
    }

    private func privacySettingsCard(for container: TabContainer) -> some View {
        SettingsCard(header: "Privacy") {
            Text(
                "These protections apply only to \(container.name). Open tabs in this space are refreshed automatically."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Toggle(
                "Block third-party trackers",
                isOn: privacyBinding(for: container, keyPath: \.blockThirdPartyTrackers)
            )
            Toggle(
                "Block fingerprinting",
                isOn: privacyBinding(for: container, keyPath: \.blockFingerprinting)
            )

            Text(
                "Reduces browser and device fingerprint surface for this space. This does not block cookies or other storage by itself."
            )
            .font(.caption)
            .foregroundStyle(.secondary)

            Divider()

            Picker(
                "Cookies",
                selection: privacyBinding(for: container, keyPath: \.cookiesPolicy)
            ) {
                ForEach(CookiesPolicy.allCases) { policy in
                    Text(policy.rawValue).tag(policy)
                }
            }
            .pickerStyle(.radioGroup)
        }
    }

    private func privacyBinding<Value>(
        for container: TabContainer,
        keyPath: WritableKeyPath<SpacePrivacySettings, Value>
    ) -> Binding<Value> {
        Binding(
            get: {
                settings.privacySettings(for: container.id)[keyPath: keyPath]
            },
            set: { newValue in
                var updatedSettings = settings.privacySettings(for: container.id)
                updatedSettings[keyPath: keyPath] = newValue
                settings.setPrivacySettings(updatedSettings, for: container.id)
                settings.notifySpacePrivacySettingsChanged(for: container.id)
            }
        )
    }
}

// swiftlint:enable type_body_length
