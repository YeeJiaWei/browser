import AppKit
@testable import Ora
import Testing

@MainActor
@Suite(.serialized)
final class QuitConfirmationTests {
    private let dialogs = DialogManager()
    private let window = NSWindow(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: true)
    private let silent = NSWindow(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: true)
    private var replies: [Bool] = []
    private var raised: [NSWindow] = []
    private lazy var quit = QuitConfirmation { [unowned self] in self.replies.append($0) }
    private var observer: NSObjectProtocol?

    init() {
        [window, silent].forEach { $0.isReleasedWhenClosed = false }
        observer = NotificationCenter.default.addObserver(
            forName: .quitRequested, object: window, queue: .main
        ) { [unowned self] _ in
            MainActor.assumeIsolated { self.quit.show(in: self.window, dialogManager: self.dialogs) }
        }
    }

    deinit {
        observer.map(NotificationCenter.default.removeObserver)
    }

    // Asks to quit with these windows open, frontmost first.
    private func ask(_ windows: [NSWindow]) -> NSApplication.TerminateReply {
        quit.ask(in: windows) { raised.append($0) }
    }

    @Test func quitsAtOnceWhenNoWindowAnswers() {
        #expect(ask([]) == .terminateNow)
        #expect(ask([silent]) == .terminateNow)
        #expect(raised.isEmpty)
    }

    @Test func asksInTheFirstWindowThatAnswers() {
        #expect(ask([silent, window]) == .terminateLater)
        #expect(raised == [window])
        #expect(dialogs.dialogs.count == 1)
        #expect(replies.isEmpty)
        dialogs.dismissTop()
    }

    @Test func confirmingRepliesOnce() {
        _ = ask([window])
        dialogs.dialogs.last?.onConfirm?()
        dialogs.dismissTop()
        window.close()

        #expect(replies == [true])
    }

    @Test func dismissingRepliesOnce() {
        _ = ask([window])
        dialogs.dismissTop()
        dialogs.dismissTop()
        window.close()

        #expect(replies == [false])
    }

    @Test func closingTheWindowCancelsTheQuit() {
        _ = ask([window])
        window.close()

        #expect(replies == [false])
        #expect(dialogs.dialogs.isEmpty)
    }

    @Test func canAskAgainAfterACancel() {
        _ = ask([window])
        dialogs.dismissTop()

        #expect(ask([window]) == .terminateLater)
        dialogs.dialogs.last?.onConfirm?()
        #expect(replies == [false, true])
    }
}
