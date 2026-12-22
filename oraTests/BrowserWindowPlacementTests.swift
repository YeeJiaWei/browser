import Foundation
@testable import Ora
import Testing

struct BrowserWindowPlacementTests {
    private let screen = CGRect(x: 0, y: 65, width: 1800, height: 1065)
    private let saved = CGRect(x: 100, y: 150, width: 1255, height: 858)

    @Test func theFirstWindowTakesTheSavedFrame() {
        #expect(BrowserWindowPlacement.frame(saved: saved, others: [], screens: [screen]) == saved)
    }

    @Test func aWindowWithoutASavedFrameIsCenteredAtTheDefaultSize() {
        let frame = BrowserWindowPlacement.frame(saved: nil, others: [], screens: [screen])

        #expect(frame.size == BrowserWindowPlacement.defaultSize)
        #expect(frame.midX == screen.midX)
        #expect(screen.contains(frame))
    }

    @Test(arguments: [CGSize(width: 500, height: 392), CGSize(width: 500, height: 360), CGSize(width: 1, height: 1)])
    func aSavedFrameAtTheMinimumSizeIsNotRestored(size: CGSize) {
        let bad = CGRect(origin: CGPoint(x: 100, y: 100), size: size)
        let frame = BrowserWindowPlacement.frame(saved: bad, others: [], screens: [screen])

        #expect(!BrowserWindowPlacement.isWorthKeeping(bad))
        #expect(frame.size == BrowserWindowPlacement.defaultSize)
    }

    @Test func aNarrowTallWindowIsWorthKeeping() {
        #expect(BrowserWindowPlacement.isWorthKeeping(CGRect(x: 0, y: 0, width: 500, height: 900)))
    }

    @Test func laterWindowsKeepTheSavedSizeAndDoNotCoverAnother() {
        var open: [CGRect] = []
        for _ in 0 ..< 12 {
            let frame = BrowserWindowPlacement.frame(saved: saved, others: open, screens: [screen])
            #expect(frame.size == saved.size)
            #expect(screen.contains(frame))
            #expect(!open.contains { $0.origin == frame.origin })
            open.append(frame)
        }
    }

    @Test func aSecondWindowAsLargeAsTheScreenIsStillMoved() {
        let frame = BrowserWindowPlacement.frame(saved: screen, others: [screen], screens: [screen])

        #expect(frame.size == screen.size)
        #expect(frame.origin != screen.origin)
        #expect(frame.intersects(screen))
    }

    @Test func aFrameFromADisconnectedDisplayMovesToTheMainScreen() {
        let away = CGRect(x: 3000, y: 2000, width: 1255, height: 858)
        let frame = BrowserWindowPlacement.frame(saved: away, others: [], screens: [screen])

        #expect(frame.size == away.size)
        #expect(screen.contains(frame))
    }

    @Test func aFrameLargerThanTheScreenIsMadeToFit() {
        let small = CGRect(x: 0, y: 0, width: 1000, height: 700)

        #expect(BrowserWindowPlacement.frame(saved: saved, others: [], screens: [small]) == small)
    }

    @Test func aFrameStaysOnTheSecondDisplay() {
        let second = CGRect(x: 1800, y: 0, width: 1920, height: 1080)
        let onSecond = CGRect(x: 1900, y: 100, width: 1200, height: 800)

        #expect(BrowserWindowPlacement.frame(saved: onSecond, others: [], screens: [screen, second]) == onSecond)
    }
}
