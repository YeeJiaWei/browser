import Foundation

enum StdioRelay {
    static let flag = "--mcp-stdio"
    static let startTimeout: TimeInterval = 15

    // Relays JSON-RPC lines between stdin/stdout and the running app until stdin closes.
    static func run() -> Never {
        signal(SIGPIPE, SIG_IGN)
        guard let info = ensureServer() else {
            FileHandle.standardError.write(Data("Ora did not start its MCP server in \(Int(startTimeout)) s.\n".utf8))
            exit(1)
        }
        let client = StdioRelayClient(info: info)
        while let line = readLine(strippingNewline: true) {
            if !line.trimmingCharacters(in: .whitespaces).isEmpty {
                client.handle(line: line)
            }
        }
        client.finish()
        exit(0)
    }

    // Returns the server info of a running server, starting Ora in the background when it does not answer.
    static func ensureServer() -> ServerInfo? {
        if let info = ServerInfoFile.read(), isTrusted(info) { return info }
        launchApp()
        let attempts = Int(startTimeout / 0.25)
        for _ in 0 ..< attempts {
            Thread.sleep(forTimeInterval: 0.25)
            if let info = ServerInfoFile.read(), isTrusted(info) { return info }
        }
        return nil
    }

    // Tells whether the server is this Ora and answers a request that carries no token (401 without one).
    static func isTrusted(_ info: ServerInfo) -> Bool {
        guard ServerIdentity.verify(info),
              let url = URL(string: "http://127.0.0.1:\(info.port)/mcp")
        else {
            return false
        }
        var request = URLRequest(url: url, timeoutInterval: 1)
        request.httpMethod = "GET"
        return StdioRelayClient.send(request, session: .shared)?.status == 401
    }

    // Starts this Ora bundle in the background with open -g.
    static func launchApp() {
        let bundleURL = Bundle.main.bundleURL
        guard bundleURL.pathExtension == "app" else { return }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = ["-g", bundleURL.path]
        try? process.run()
        process.waitUntilExit()
    }
}
