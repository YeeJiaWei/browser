import Foundation

enum MCPServerError: LocalizedError {
    case noFreePort

    var errorDescription: String? {
        switch self {
        case .noFreePort:
            "No free port between \(MCPServer.defaultPort) and \(MCPServer.defaultPort + MCPServer.extraPorts)."
        }
    }
}
