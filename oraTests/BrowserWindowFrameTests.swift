import AppKit
@testable import Ora
import SwiftUI
import Testing

@MainActor
@Suite(.serialized)
final class BrowserWindowFrameTests {
    private static let suite = "BrowserWindowFrameTests"
    private let defaults: UserDefaults
    private let store: BrowserWindowFrameStore
    private let origin: CGPoint
    private let good: CGRect

    init() throws {
        defaults = try #require(UserDefaults(suiteName: Self.suite))
        defaults.removePersistentDomain(forName: Self.suite)
        store = BrowserWindowFrameStore(defaults: defaults, name: "test")
        origin = try #require(NSScreen.screens.first).visibleFrame.origin
        good = CGRect(x: origin.x + 40, y: origin.y + 40, width: 700, height: 500)
    }

    deinit {
        defaults.removePersistentDomain(forName: Self.suite)
    }

    // Opens a plain browser window behind the others.
    private func openWindow(_ frame: CGRect) -> NSWindow {
        WindowFactory.makeMainWindow(rootView: Color.clear, frame: frame, inFront: false)
    }

    // Lets the work that waits for the next main queue turn finish.
    private func nextTurn() async {
        await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
    }

    @Test func readsTheFormatThatNSWindowSaved() {
        defaults.set("0 91 1255 858 0 0 1512 949 ", forKey: "NSWindow Frame test")

        #expect(store.load() == CGRect(x: 0, y: 91, width: 1255, height: 858))
    }

    @Test func doesNotLoadOrSaveTheMinimumSize() {
        defaults.set("0 91 500 392 0 0 1512 949 ", forKey: "NSWindow Frame test")
        #expect(store.load() == nil)

        store.save(good, screen: .zero)
        store.save(CGRect(x: 0, y: 0, width: 500, height: 392), screen: .zero)
        #expect(store.load() == good)
    }

    @Test func aTrackedWindowOpensAtTheSavedFrame() async {
        store.save(good, screen: .zero)
        let window = openWindow(CGRect(x: origin.x, y: origin.y, width: 900, height: 600))
        defer { window.close() }

        let memory = BrowserWindowFrame(store: store)
        memory.track(window, isPrivate: false)
        await nextTurn()

        #expect(window.frame == good)
    }

    @Test func remembersAFrameOnlyAfterItChanges() async {
        let window = openWindow(good)
        let memory = BrowserWindowFrame(store: store)
        memory.track(window, isPrivate: false)
        await nextTurn()
        memory.saveFrontmost()
        #expect(store.load() == nil)

        window.setFrame(good.insetBy(dx: 20, dy: 20), display: false)
        window.setFrame(CGRect(origin: good.origin, size: CGSize(width: 500, height: 392)), display: false)
        window.close()

        #expect(store.load() == good.insetBy(dx: 20, dy: 20))
    }

    @Test func aSecondWindowTakesTheSavedSizeBesideTheFirst() async {
        store.save(good, screen: .zero)
        let memory = BrowserWindowFrame(store: store)
        let first = openWindow(good)
        let second = openWindow(good)
        defer { [first, second].forEach { $0.close() } }

        memory.track(first, isPrivate: false)
        memory.track(second, isPrivate: false)
        await nextTurn()

        #expect(first.frame.size == good.size)
        #expect(second.frame.size == good.size)
        #expect(first.frame.origin != second.frame.origin)
    }

    @Test func aLaterPrivateWindowKeepsItsOwnFrame() async {
        store.save(good, screen: .zero)
        let memory = BrowserWindowFrame(store: store)
        let first = openWindow(good)
        let own = good.insetBy(dx: 30, dy: 30)
        let second = openWindow(own)
        defer { [first, second].forEach { $0.close() } }

        memory.track(first, isPrivate: false)
        memory.track(second, isPrivate: true)
        await nextTurn()

        #expect(second.frame == own)
    }
}
