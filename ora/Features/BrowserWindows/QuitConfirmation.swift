import AppKit
import SwiftUI

// Asks before Ora quits, and gives macOS exactly one answer for each question.
@MainActor
final class QuitConfirmation {
    static let shared = QuitConfirmation { NSApp.reply(toApplicationShouldTerminate: $0) }

    private let reply: (Bool) -> Void
    private var isPending = false
    private var closeObserver: NSObjectProtocol?
    private var dismissDialog: (() -> Void)?

    init(reply: @escaping (Bool) -> Void) {
        self.reply = reply
    }

    // Asks in the first window that shows the dialog, or quits at once when none does.
    func ask(in windows: [NSWindow], bringForward: (NSWindow) -> Void) -> NSApplication.TerminateReply {
        for window in windows {
            NotificationCenter.default.post(name: .quitRequested, object: window)
            guard isPending else { continue }
            bringForward(window)
            return .terminateLater
        }
        return .terminateNow
    }

    // Shows the dialog in a window; closing that window cancels the quit.
    func show(in window: NSWindow?, dialogManager: DialogManager) {
        guard let window, !isPending else { return }
        isPending = true
        dialogManager.confirm(
            title: "Quit Ora?",
            message: "Are you sure you want to quit?",
            iconImage: Image("OraColorLogo"),
            confirmLabel: "Quit",
            variant: .destructive,
            onConfirm: { self.finish(quit: true) },
            onCancel: { self.finish(quit: false) }
        )
        guard let dialogID = dialogManager.dialogs.last?.id else { return finish(quit: false) }
        dismissDialog = { dialogManager.dismiss(id: dialogID) }
        closeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification, object: window, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.dismissDialog?() }
        }
    }

    // Sends the answer one time.
    private func finish(quit: Bool) {
        guard isPending else { return }
        isPending = false
        closeObserver.map(NotificationCenter.default.removeObserver)
        closeObserver = nil
        dismissDialog = nil
        reply(quit)
    }
}
