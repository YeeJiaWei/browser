import Foundation
import Network
import os.log

private let logger = Logger(subsystem: "com.orabrowser.ora", category: "MCP")

final class MCPConnection: @unchecked Sendable {
    static let headerTimeout: TimeInterval = 10
    static let bodyTimeout: TimeInterval = 120

    typealias Handler = (HTTPRequest) async -> HTTPResponse

    private let connection: NWConnection
    private let queue: DispatchQueue
    private let requestGuard: MCPRequestGuard
    private let handler: Handler
    private var buffer = Data()
    private var peerClosed = false
    private var isClosed = false
    private var timeout: DispatchWorkItem?
    private var isWaitingForBody = false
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

    // Checks the headers as soon as they are complete, then answers the request once its body has arrived.
    private func processBuffer() {
        guard !isClosed else { return }
        switch HTTPRequestParser.parseHead(buffer) {
        case .incomplete:
            armTimeout(seconds: Self.headerTimeout)
            receiveOrClose()
        case let .failure(status, reason):
            cancelTimeout()
            buffer.removeAll()
            send(.text(reason, status: status), keepAlive: false)
        case let .head(head, bodyStart, bodyLength):
            if let rejection = requestGuard.rejection(for: head) {
                cancelTimeout()
                buffer.removeAll()
                send(rejection, keepAlive: false)
            } else if buffer.count - bodyStart < bodyLength {
                armTimeout(seconds: Self.bodyTimeout, isBody: true)
                receiveOrClose()
            } else {
                answerRequest()
            }
        }
    }

    // Parses the complete request at the start of the buffer and runs its handler.
    private func answerRequest() {
        cancelTimeout()
        guard case let .request(request, consumed) = HTTPRequestParser.parse(buffer) else {
            close()
            return
        }
        buffer = Data(buffer.dropFirst(consumed))
        let keepAlive = !request.wantsClose && !peerClosed
        Task { [handler, weak self] in
            let response = await handler(request)
            self?.queue.async { self?.send(response, keepAlive: keepAlive) }
        }
    }

    // Reads more bytes, or closes when the peer has already closed.
    private func receiveOrClose() {
        if peerClosed { close() } else { receive() }
    }

    // Closes the connection after the time limit unless a timer of the same kind runs already.
    private func armTimeout(seconds: TimeInterval, isBody: Bool = false) {
        if timeout != nil, isWaitingForBody == isBody { return }
        cancelTimeout()
        isWaitingForBody = isBody
        let item = DispatchWorkItem { [weak self] in
            logger.debug("Closed a connection that sent its request too slowly")
            self?.close()
        }
        timeout = item
        queue.asyncAfter(deadline: .now() + seconds, execute: item)
    }

    // Stops the running time limit.
    private func cancelTimeout() {
        timeout?.cancel()
        timeout = nil
        isWaitingForBody = false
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
        cancelTimeout()
        connection.cancel()
        onClose?()
        onClose = nil
    }
}
