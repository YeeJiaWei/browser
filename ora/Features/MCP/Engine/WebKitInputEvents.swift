import AppKit
import WebKit

@MainActor
enum WebKitInputEvents {
    private static var eventNumber = 1

    // Returns how many view points one CSS pixel of the page takes.
    static func pageScale(_ webView: WKWebView) -> CGFloat {
        ViewportMapping.pageScale(pageZoom: webView.pageZoom, magnification: webView.magnification)
    }

    // Converts a CSS point of the viewport to a point in the web view.
    static func viewPoint(_ point: CGPoint, in webView: WKWebView) -> CGPoint {
        ViewportMapping.viewPoint(
            point, scale: pageScale(webView), boundsHeight: webView.bounds.height, isFlipped: webView.isFlipped
        )
    }

    // Sends a native left-button mouse event straight to the web view, without the window or the real pointer.
    static func mouse(_ event: AgentMouseEvent, to webView: WKWebView) throws {
        let window = try window(of: webView)
        let type: NSEvent.EventType = switch event.phase {
        case .move: .mouseMoved
        case .down: .leftMouseDown
        case .drag: .leftMouseDragged
        case .up: .leftMouseUp
        }
        eventNumber += 1
        guard let nsEvent = NSEvent.mouseEvent(
            with: type,
            location: webView.convert(viewPoint(event.point, in: webView), to: nil),
            modifierFlags: event.modifiers.eventFlags,
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            eventNumber: eventNumber,
            clickCount: event.clickCount,
            pressure: event.phase == .down || event.phase == .drag ? 1 : 0
        ) else {
            throw AgentError("Ora could not build the mouse event.")
        }
        switch event.phase {
        case .move: webView.mouseMoved(with: nsEvent)
        case .down: webView.mouseDown(with: nsEvent)
        case .drag: webView.mouseDragged(with: nsEvent)
        case .up: webView.mouseUp(with: nsEvent)
        }
    }

    // Sends a native pixel scroll-wheel event straight to the web view.
    static func scroll(
        at point: CGPoint,
        delta: CGVector,
        modifiers: KeyModifiers,
        to webView: WKWebView
    ) throws {
        let window = try window(of: webView)
        let screenPoint = window.convertPoint(toScreen: webView.convert(viewPoint(point, in: webView), to: nil))
        let primaryTop = NSScreen.screens.first?.frame.maxY ?? 0
        guard let cgEvent = CGEvent(
            scrollWheelEvent2Source: nil,
            units: .pixel,
            wheelCount: 2,
            wheel1: wheelPixels(-delta.dy),
            wheel2: wheelPixels(-delta.dx),
            wheel3: 0
        ) else {
            throw AgentError("Ora could not build the scroll event.")
        }
        cgEvent.location = CGPoint(x: screenPoint.x, y: primaryTop - screenPoint.y)
        cgEvent.flags = CGEventFlags(rawValue: UInt64(modifiers.eventFlags.rawValue))
        cgEvent.setIntegerValueField(.mouseEventWindowUnderMousePointer, value: Int64(window.windowNumber))
        cgEvent.setIntegerValueField(
            .mouseEventWindowUnderMousePointerThatCanHandleThisEvent,
            value: Int64(window.windowNumber)
        )
        guard let nsEvent = NSEvent(cgEvent: cgEvent) else { throw AgentError("Ora could not build the scroll event.") }
        webView.scrollWheel(with: nsEvent)
    }

    // Converts a scroll distance to whole wheel pixels, limited to a sane range (0 for NaN).
    static func wheelPixels(_ value: Double) -> Int32 {
        value.isNaN ? 0 : Int32(min(max(value.rounded(), -100_000), 100_000))
    }

    // Sends a native key down or key up straight to the web view.
    static func key(_ press: KeyPress, isDown: Bool, to webView: WKWebView) throws {
        let window = try window(of: webView)
        let mac = MacKeyCodes.lookup(key: press.key)
        var flags = press.modifiers.eventFlags
        if MacKeyCodes.isFunctionKey(mac.characters) { flags.insert(.function) }
        guard let event = NSEvent.keyEvent(
            with: isDown ? .keyDown : .keyUp,
            location: .zero,
            modifierFlags: flags,
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            characters: mac.characters,
            charactersIgnoringModifiers: MacKeyCodes.unshifted(mac.characters),
            isARepeat: false,
            keyCode: mac.code
        ) else {
            throw AgentError("Ora could not build the key event for \(press.key).")
        }
        SyntheticKeyGuard.shared.track(event)
        if isDown { webView.keyDown(with: event) } else { webView.keyUp(with: event) }
    }

    // Inserts text into the focused element of the page, as the keyboard's text input does.
    static func insertText(_ text: String, to webView: WKWebView) {
        webView.insertText(text)
    }

    // Runs the select-all editing command on the web view's focused frame.
    static func editingCommand(_ name: String, on webView: WKWebView) {
        guard name == "selectAll" else { return }
        webView.selectAll(nil)
    }

    // Returns the window of a web view, which native events need.
    private static func window(of webView: WKWebView) throws -> NSWindow {
        guard let window = webView.window else {
            throw AgentError("The tab's page is not in a window, so it cannot take input.")
        }
        return window
    }
}
