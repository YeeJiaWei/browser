import Foundation
import Network

final class MCPServer: @unchecked Sendable {
    static let defaultPort: UInt16 = 47810
    static let extraPorts: UInt16 = 20
    static let maxConnections = 32

    private let queue = DispatchQueue(label: "com.orabrowser.ora.mcp-server")
    private let handler: MCPConnection.Handler
    private var listener: NWListener?
    private var connections: [ObjectIdentifier: MCPConnection] = [:]

    init(handler: @escaping MCPConnection.Handler) {
        self.handler = handler
    }

    // Listens on 127.0.0.1 at the default port or one of the next 20, and returns the port.
    func start(token: String) async throws -> UInt16 {
        var lastError: Error = MCPServerError.noFreePort
        for port in Self.defaultPort ... Self.defaultPort + Self.extraPorts {
            do {
                let listener = try await listen(on: port, requestGuard: MCPRequestGuard(token: token, port: port))
                self.listener = listener
                return port
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    // Stops listening and drops open connections.
    func stop() {
        listener?.cancel()
        listener = nil
    }

    // Starts a listener on one port and waits until it is ready or fails.
    private func listen(on port: UInt16, requestGuard: MCPRequestGuard) async throws -> NWListener {
        guard let nwPort = NWEndpoint.Port(rawValue: port) else { throw MCPServerError.noFreePort }
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: nwPort)
        let listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { [weak self] connection in
            self?.accept(connection, requestGuard: requestGuard)
        }
        return try await withCheckedThrowingContinuation { continuation in
            listener.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    listener.stateUpdateHandler = nil
                    continuation.resume(returning: listener)
                case let .failed(error), let .waiting(error):
                    listener.stateUpdateHandler = nil
                    listener.cancel()
                    continuation.resume(throwing: error)
                default:
                    break
                }
            }
            listener.start(queue: queue)
        }
    }

    // Tells whether one more connection fits under the limit.
    static func canAccept(openConnections: Int) -> Bool {
        openConnections < maxConnections
    }

    // Keeps a new connection alive until it closes.
    private func accept(_ connection: NWConnection, requestGuard: MCPRequestGuard) {
        guard Self.canAccept(openConnections: connections.count) else {
            connection.cancel()
            return
        }
        let mcpConnection = MCPConnection(
            connection: connection,
            queue: queue,
            requestGuard: requestGuard,
            handler: handler
        )
        let key = ObjectIdentifier(mcpConnection)
        connections[key] = mcpConnection
        mcpConnection.onClose = { [weak self] in
            self?.queue.async { self?.connections[key] = nil }
        }
        mcpConnection.start()
    }
}
