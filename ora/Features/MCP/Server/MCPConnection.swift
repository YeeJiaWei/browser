import Foundation
import Network

final class MCPConnection: @unchecked Sendable {
    typealias Handler = (HTTPRequest) async -> HTTPResponse

    private let connection: NWConnection
    private let queue: DispatchQueue
    private let requestGuard: MCPRequestGuard
    private let handler: Handler
    private var buffer = Data()
    private var peerClosed = false
    private var isClosed = false
    var onClose: (() -> Void)?

    init(connection: NWConnection, queue: DispatchQueue, requestGuard: MCPRequestGuard, handler: @escaping Handler) {
        self.connection = connection
        self.queue = queue
        self.requestGuard = requestGuard
        self.handler = handler
    }

    // Starts the connection and reads the first request.
    func start() {
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed, .cancelled: self?.close()
            default: break
            }
        }
        connection.start(queue: queue)
        receive()
    }

    // Reads more bytes from the peer.
    private func receive() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1 << 20) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if let data { buffer.append(data) }
            if isComplete { peerClosed = true }
            if error != nil {
                close()
                return
            }
            processBuffer()
        }
    }

    // Answers the next complete request in the buffer, or reads more.
    private func processBuffer() {
        guard !isClosed else { return }
        switch HTTPRequestParser.parse(buffer) {
        case .incomplete:
            if peerClosed { close() } else { receive() }
        case let .failure(status, reason):
            buffer.removeAll()
            send(.text(reason, status: status), keepAlive: false)
        case let .request(request, consumed):
            buffer = Data(buffer.dropFirst(consumed))
            let keepAlive = !request.wantsClose && !peerClosed
            if let rejection = requestGuard.rejection(for: request) {
                send(rejection, keepAlive: keepAlive)
                return
            }
            Task { [handler, weak self] in
                let response = await handler(request)
                self?.queue.async { self?.send(response, keepAlive: keepAlive) }
            }
        }
    }

    // Writes a response, then reads the next request or closes.
    private func send(_ response: HTTPResponse, keepAlive: Bool) {
        connection.send(
            content: response.serialized(keepAlive: keepAlive),
            completion: .contentProcessed { [weak self] error in
                guard let self else { return }
                if error != nil || !keepAlive {
                    close()
                } else {
                    processBuffer()
                }
            }
        )
    }

    // Cancels the connection once.
    private func close() {
        guard !isClosed else { return }
        isClosed = true
        connection.cancel()
        onClose?()
        onClose = nil
    }
}
