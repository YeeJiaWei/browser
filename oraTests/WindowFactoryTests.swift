import AppKit
@testable import Ora
import SwiftUI
import Testing

@MainActor
@Suite(.serialized)
struct WindowFactoryTests {
    private final class Content: ObservableObject {
        @Published var width: CGFloat = 100
    }

    private struct ContentView: View {
        @ObservedObject var content: Content

        var body: some View {
            Color.clear.frame(minWidth: content.width, maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private let frame: CGRect

    init() throws {
        let origin = try #require(NSScreen.screens.first).visibleFrame.origin
        frame = CGRect(x: origin.x + 20, y: origin.y + 20, width: 1000, height: 640)
    }

    // Waits until the condition is true, for five seconds at most.
    private func wait(for condition: () -> Bool) async throws {
        for _ in 0 ..< 100 where !condition() {
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    @Test func theWindowKeepsItsFrameWhenTheContentChanges() async throws {
        let content = Content()
        let window = WindowFactory.makeMainWindow(rootView: ContentView(content: content), frame: frame, inFront: false)
        defer { window.close() }
        #expect(window.frame == frame)

        try await Task.sleep(for: .milliseconds(300))
        content.width = 1300
        try await Task.sleep(for: .milliseconds(300))

        #expect(window.frame == frame)
        #expect(window.contentMinSize.width == 500)
        #expect(window.contentMinSize.height >= 360)
        #expect(!window.isKeyWindow)
    }

    @Test func aBrowserWindowKeepsItsSizeAnswersCommandsAndCloses() async throws {
        let window = WindowFactory.makeMainWindow(
            rootView: OraRoot(isPrivate: true).environmentObject(DefaultBrowserManager.shared),
            frame: frame,
            inFront: false
        )
        try await wait { BrowserWindows.shared.frontToBack().contains(window) }

        #expect(BrowserWindows.shared.frontToBack().contains(window))
        #expect(window.frame.size == frame.size)
        window.performClose(nil)
        #expect(!window.isVisible)
        #expect(!BrowserWindows.shared.frontToBack().contains(window))
    }

    @Test func aClosedBrowserWindowReleasesItsContentAndStopsAnswering() async throws {
        let window = BrowserWindows.shared.open(inFront: false)
        weak var content = window.contentViewController
        try await wait { BrowserWindows.shared.frontToBack().contains(window) }
        #expect(BrowserWindows.shared.frontToBack().contains(window))

        window.close()
        try await wait { content == nil }

        #expect(content == nil)
        #expect(QuitConfirmation.shared.ask(in: [window], bringForward: { _ in }) == .terminateNow)
    }
}
