import Foundation

final class StdioRelayClient {
    struct Reply {
        let status: Int
        let sessionID: String?
        let body: Data
    }

    private static let workingFolderLabel = SessionLabel.folderName(ofPath: FileManager.default.currentDirectoryPath)

    private var info: ServerInfo
    private var sessionID: String?
    private var initializeBody: Data?
    private let stateLock = NSLock()
    private let outputLock = NSLock()
    private let pending = DispatchGroup()
    private let queue = DispatchQueue(label: "com.orabrowser.ora.mcp-relay", attributes: .concurrent)
    private let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 600
        configuration.timeoutIntervalForResource = 600
        return URLSession(configuration: configuration)
    }()

    init(info: ServerInfo) {
        self.info = info
    }

    // Forwards one JSON-RPC line; initialize runs first and alone, the rest run in parallel.
    func handle(line: String) {
        let body = Data(line.utf8)
        let message = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any]
        let id = message?["id"]
        if message?["method"] as? String == "initialize" {
            stateLock.withLock { initializeBody = body }
            forward(body, id: id, isInitialize: true)
            return
        }
        pending.enter()
        queue.async { [self] in
            forward(body, id: id, isInitialize: false)
            pending.leave()
        }
    }

    // Waits for the requests still in flight, then ends the session.
    func finish() {
        pending.wait()
        let current = stateLock.withLock { info }
        guard let sessionID = stateLock.withLock({ sessionID }),
              ServerIdentity.verify(current),
              let url = URL(string: "http://127.0.0.1:\(current.port)/mcp")
        else {
            return
        }
        var request = URLRequest(url: url, timeoutInterval: 5)
        request.httpMethod = "DELETE"
        request.setValue("Bearer \(current.token)", forHTTPHeaderField: "Authorization")
        request.setValue(sessionID, forHTTPHeaderField: MCPProtocolHandler.sessionHeader)
        _ = Self.send(request, session: session)
    }

    // Posts a message and writes the reply; retries once after Ora restarts or forgets the session.
    private func forward(_ body: Data, id: Any?, isInitialize: Bool) {
        var retried = false
        while true {
            let usedSession = stateLock.withLock { sessionID }
            guard let reply = post(body, sessionID: isInitialize ? nil : usedSession) else {
                if !retried, reconnect(after: usedSession, isInitialize: isInitialize) {
                    retried = true
                    continue
                }
                writeError(id: id, message: "Ora is not answering. Start Ora and try again.")
                return
            }
            if reply.status == 404, !isInitialize, !retried, renewSession(after: usedSession) {
                retried = true
                continue
            }
            switch reply.status {
            case 200:
                if isInitialize { stateLock.withLock { sessionID = reply.sessionID } }
                writeLine(reply.body)
            case 202:
                break
            default:
                let text = String(data: reply.body, encoding: .utf8) ?? ""
                writeError(id: id, message: "Ora answered HTTP \(reply.status): \(text)")
            }
            return
        }
    }

    // Finds the server again (starting Ora if needed) and opens a new session.
    private func reconnect(after usedSession: String?, isInitialize: Bool) -> Bool {
        guard let fresh = StdioRelay.ensureServer() else { return false }
        stateLock.withLock { info = fresh }
        return isInitialize || renewSession(after: usedSession)
    }

    // Replays the client's initialize to get a new session id, unless another request already did.
    private func renewSession(after usedSession: String?) -> Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        if sessionID != usedSession { return true }
        guard let initializeBody,
              let reply = post(initializeBody, sessionID: nil, info: info),
              reply.status == 200,
              let newSession = reply.sessionID
        else {
            return false
        }
        sessionID = newSession
        let initialized = Data(#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#.utf8)
        _ = post(initialized, sessionID: newSession, info: info)
        return true
    }

    // Posts a body to /mcp with the current server info.
    private func post(_ body: Data, sessionID: String?) -> Reply? {
        post(body, sessionID: sessionID, info: stateLock.withLock { info })
    }

    // Posts a body to /mcp of a given server, only after the server proves to be this Ora.
    private func post(_ body: Data, sessionID: String?, info: ServerInfo) -> Reply? {
        guard ServerIdentity.verify(info),
              let url = URL(string: "http://127.0.0.1:\(info.port)/mcp") else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(info.token)", forHTTPHeaderField: "Authorization")
        if let sessionID { request.setValue(sessionID, forHTTPHeaderField: MCPProtocolHandler.sessionHeader) }
        if let label = Self.workingFolderLabel {
            request.setValue(SessionLabel.encodeForHeader(label), forHTTPHeaderField: SessionLabel.header)
        }
        return Self.send(request, session: session)
    }

    // Sends a request and waits for its reply, or returns nil on a network error.
    static func send(_ request: URLRequest, session: URLSession) -> Reply? {
        let done = DispatchSemaphore(value: 0)
        var reply: Reply?
        session.dataTask(with: request) { data, response, _ in
            if let http = response as? HTTPURLResponse {
                reply = Reply(
                    status: http.statusCode,
                    sessionID: http.value(forHTTPHeaderField: MCPProtocolHandler.sessionHeader),
                    body: data ?? Data()
                )
            }
            done.signal()
        }.resume()
        done.wait()
        return reply
    }

    // Writes a JSON-RPC error for a request (notifications get none).
    private func writeError(id: Any?, message: String) {
        guard let id, !(id is NSNull) else { return }
        let error: [String: Any] = ["jsonrpc": "2.0", "id": id, "error": ["code": -32603, "message": message]]
        if let data = try? JSONSerialization.data(withJSONObject: error) {
            writeLine(data)
        }
    }

    // Writes one line to stdout.
    private func writeLine(_ data: Data) {
        var line = data
        line.append(0x0A)
        outputLock.withLock { FileHandle.standardOutput.write(line) }
    }
}
