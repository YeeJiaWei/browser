import AppKit
@testable import Ora
import Testing

@MainActor
struct WindowReaderTests {
    @Test func itReportsAWindowThatTheViewEntersLate() async throws {
        var found: NSWindow?
        let reader = WindowReader.ReaderView()
        reader.onWindow = { found = $0 }
        let content = NSView()
        content.addSubview(reader)
        try await Task.sleep(for: .milliseconds(100))
        #expect(found == nil)

        let window = NSWindow(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView?.addSubview(content)
        for _ in 0 ..< 40 where found == nil {
            try await Task.sleep(for: .milliseconds(50))
        }

        #expect(found === window)
    }
}
