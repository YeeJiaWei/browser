import AppKit
import Foundation

@MainActor
protocol AgentPage: AnyObject {
    var currentURL: URL? { get }
    var title: String? { get }
    var isLoading: Bool { get }
    var canGoBack: Bool { get }
    var canGoForward: Bool { get }

    // Loads a URL and waits until the load ends or the timeout passes.
    func load(_ url: URL, timeout: TimeInterval) async -> AgentLoadOutcome

    // Goes back, forward or reloads, and waits until the load ends or the timeout passes.
    func perform(_ step: AgentHistoryStep, timeout: TimeInterval) async -> AgentLoadOutcome

    // Waits for a load that has started or is about to start.
    func waitForLoad(_ waiter: PageLoadWaiter, timeout: TimeInterval) async -> AgentLoadOutcome

    // Returns a waiter that sees the next load of this page.
    func makeLoadWaiter() -> PageLoadWaiter

    // Runs a script in a world and returns its value.
    func evaluate(_ script: String, in world: AgentScriptWorld) async throws -> Any?

    // Runs an async function body with arguments in a world and returns its value.
    func callAsync(_ body: String, arguments: [String: Any], in world: AgentScriptWorld) async throws -> Any?

    // Takes a snapshot of the visible page, or of a rect of it.
    func snapshot(rect: CGRect?) async throws -> NSImage

    // Adds a user script that runs on every later load of this page.
    func addUserScript(_ source: String, injectionTime: AgentScriptInjectionTime, in world: AgentScriptWorld)

    // Adds a handler for messages sent with window.webkit.messageHandlers[name].postMessage.
    func addMessageHandler(name: String, in world: AgentScriptWorld, handler: @escaping (Any) -> Void)

    // Removes what the agent added to the page.
    func detach()
}
