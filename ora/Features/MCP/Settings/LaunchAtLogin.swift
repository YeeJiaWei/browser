import Foundation
import ServiceManagement

@MainActor
final class LaunchAtLogin: ObservableObject {
    @Published private(set) var isEnabled = SMAppService.mainApp.status == .enabled
    @Published private(set) var problem: String?

    // Registers or unregisters Ora as a login item and records any error.
    func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            problem = SMAppService.mainApp.status == .requiresApproval
                ? "Allow Ora in System Settings → General → Login Items." : nil
        } catch {
            problem = error.localizedDescription
        }
        isEnabled = SMAppService.mainApp.status == .enabled
    }
}
