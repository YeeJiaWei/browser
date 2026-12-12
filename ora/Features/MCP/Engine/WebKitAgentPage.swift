import AppKit
import Foundation
import WebKit

@MainActor
final class WebKitAgentPage: AgentPage {
    static let isolatedWorld = WKContentWorld.world(name: "ora-mcp")

    let browserPage: BrowserPage
    private var webView: WKWebView {
        browserPage.engineWebView
    }

    private var messageHandlers: [(name: String, world: WKContentWorld)] = []

    init(browserPage: BrowserPage) {
        self.browserPage = browserPage
    }

    var currentURL: URL? {
        webView.url
    }

    var title: String? {
        webView.title
    }

    var isLoading: Bool {
        webView.isLoading
    }

    var canGoBack: Bool {
        webView.canGoBack
    }

    var canGoForward: Bool {
        webView.canGoForward
    }

    // Loads a URL and waits until the load ends or the timeout passes.
    func load(_ url: URL, timeout: TimeInterval) async -> AgentLoadOutcome {
        let waiter = makeLoadWaiter()
        browserPage.load(URLRequest(url: url))
        let limit = url.scheme == "about" ? min(timeout, 3) : timeout
        return await waitForLoad(waiter, timeout: limit)
    }

    // Goes back, forward or reloads, and waits until the load ends or the timeout passes.
    func perform(_ step: AgentHistoryStep, timeout: TimeInterval) async -> AgentLoadOutcome {
        let waiter = makeLoadWaiter(finishOnURLChange: step != .reload)
        switch step {
        case .back: browserPage.goBack()
        case .forward: browserPage.goForward()
        case .reload: browserPage.reload()
        }
        return await waitForLoad(waiter, timeout: timeout)
    }

    // Waits for a load that has started or is about to start.
    func waitForLoad(_ waiter: PageLoadWaiter, timeout: TimeInterval) async -> AgentLoadOutcome {
        let loaded = await waiter.wait(timeout: timeout)
        return AgentLoadOutcome(url: webView.url, title: webView.title ?? "", timedOut: !loaded)
    }

    // Returns a waiter that sees the next load of this page.
    func makeLoadWaiter() -> PageLoadWaiter {
        makeLoadWaiter(finishOnURLChange: false)
    }

    // Returns a waiter fed by the web view's isLoading (and URL, for history steps).
    private func makeLoadWaiter(finishOnURLChange: Bool) -> PageLoadWaiter {
        let waiter = PageLoadWaiter()
        let loading = webView.observe(\.isLoading, options: [.new]) { [weak waiter] webView, _ in
            MainActor.assumeIsolated { waiter?.loadingChanged(webView.isLoading) }
        }
        guard finishOnURLChange else {
            waiter.observation = loading
            return waiter
        }
        let url = webView.observe(\.url, options: [.new]) { [weak waiter] webView, _ in
            DispatchQueue.main.async {
                if !webView.isLoading { waiter?.urlChangedWithoutLoading() }
            }
        }
        waiter.observation = [loading, url] as NSArray
        return waiter
    }

    // Runs a script in a world and returns its value.
    func evaluate(_ script: String, in world: AgentScriptWorld) async throws -> Any? {
        try await withCheckedThrowingContinuation { continuation in
            webView.evaluateJavaScript(script, in: nil, in: contentWorld(world)) { result in
                continuation.resume(with: result.map { Self.unwrap($0) }.mapError(Self.scriptError))
            }
        }
    }

    // Runs an async function body with arguments in a world and returns its value.
    func callAsync(_ body: String, arguments: [String: Any], in world: AgentScriptWorld) async throws -> Any? {
        try await withCheckedThrowingContinuation { continuation in
            webView.callAsyncJavaScript(body, arguments: arguments, in: nil, in: contentWorld(world)) { result in
                continuation.resume(with: result.map { Self.unwrap($0) }.mapError(Self.scriptError))
            }
        }
    }

    // Takes a snapshot of the visible page, or of a rect of it.
    func snapshot(rect: CGRect?) async throws -> NSImage {
        let configuration = WKSnapshotConfiguration()
        if let rect { configuration.rect = rect }
        return try await withCheckedThrowingContinuation { continuation in
            webView.takeSnapshot(with: configuration) { image, error in
                if let image {
                    continuation.resume(returning: image)
                } else {
                    continuation.resume(throwing: error ?? AgentError("The page could not be captured."))
                }
            }
        }
    }

    // Adds a user script that runs on every later load of this page.
    func addUserScript(_ source: String, injectionTime: AgentScriptInjectionTime, in world: AgentScriptWorld) {
        let script = WKUserScript(
            source: source,
            injectionTime: injectionTime == .documentStart ? .atDocumentStart : .atDocumentEnd,
            forMainFrameOnly: false,
            in: contentWorld(world)
        )
        webView.configuration.userContentController.addUserScript(script)
    }

    // Adds a handler for messages sent with window.webkit.messageHandlers[name].postMessage.
    func addMessageHandler(name: String, in world: AgentScriptWorld, handler: @escaping (Any) -> Void) {
        let contentWorld = contentWorld(world)
        webView.configuration.userContentController.add(
            AgentScriptMessageHandler(onMessage: handler),
            contentWorld: contentWorld,
            name: name
        )
        messageHandlers.append((name, contentWorld))
    }

    var pageScale: CGFloat {
        WebKitInputEvents.pageScale(webView)
    }

    var overlayHost: NSView {
        webView
    }

    // Sends a native mouse event at a CSS point of the viewport.
    func sendMouse(_ event: AgentMouseEvent) throws {
        try WebKitInputEvents.mouse(event, to: webView)
    }

    // Sends a native scroll-wheel event at a CSS point of the viewport, in CSS pixels.
    func sendScroll(at point: CGPoint, delta: CGVector, modifiers: KeyModifiers) throws {
        let scale = pageScale
        let scaled = CGVector(dx: delta.dx * scale, dy: delta.dy * scale)
        try WebKitInputEvents.scroll(at: point, delta: scaled, modifiers: modifiers, to: webView)
    }

    // Sends a native key down or key up.
    func sendKey(_ press: KeyPress, isDown: Bool) throws {
        try WebKitInputEvents.key(press, isDown: isDown, to: webView)
    }

    // Inserts text into the focused element.
    func insertText(_ text: String) {
        WebKitInputEvents.insertText(text, to: webView)
    }

    // Runs an editing command such as selectAll or paste.
    func performEditingCommand(_ name: String) {
        WebKitInputEvents.editingCommand(name, on: webView)
    }

    // Removes the message handlers the agent added, which the page's teardown does not know about.
    func detach() {
        let controller = webView.configuration.userContentController
        for (name, world) in messageHandlers {
            controller.removeScriptMessageHandler(forName: name, contentWorld: world)
        }
        messageHandlers.removeAll()
    }

    // Maps an agent world to a WebKit content world.
    private func contentWorld(_ world: AgentScriptWorld) -> WKContentWorld {
        switch world {
        case .page: .page
        case .isolated: Self.isolatedWorld
        }
    }

    // Turns a WebKit script failure into the message the page script threw.
    private static func scriptError(_ error: Error) -> Error {
        let nsError = error as NSError
        guard nsError.domain == WKError.errorDomain else { return error }
        if let message = nsError.userInfo["WKJavaScriptExceptionMessage"] as? String, !message.isEmpty {
            return AgentError(message)
        }
        if nsError.code == WKError.javaScriptResultTypeIsUnsupported.rawValue {
            return AgentError("The script returned a value that cannot be sent back (use JSON-safe values).")
        }
        return AgentError(nsError.localizedDescription)
    }

    // Turns NSNull into nil.
    private static func unwrap(_ value: Any) -> Any? {
        value is NSNull ? nil : value
    }
}
