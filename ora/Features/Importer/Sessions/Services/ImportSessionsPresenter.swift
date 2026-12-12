import Foundation

extension Notification.Name {
    static let importSessions = Notification.Name("ImportSessions")
}

enum ImportSessionsPresenter {
    // Shows the import sheet as a dialog, with the Space preselected when one is given.
    static func present(dialogManager: DialogManager, containers: [TabContainer], preselected: TabContainer?) {
        dialogManager.show { id in
            ImportSessionsSheet(
                containers: containers,
                preselected: preselected,
                dismiss: { dialogManager.dismiss(id: id) }
            )
        }
    }
}
