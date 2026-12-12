import Foundation
import WebKit

final class AgentScriptMessageHandler: NSObject, WKScriptMessageHandler {
    private let onMessage: (Any) -> Void

    init(onMessage: @escaping (Any) -> Void) {
        self.onMessage = onMessage
    }

    // Passes the body of a script message to the handler.
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        onMessage(message.body)
    }
}
