import Foundation
import os.log

private let logger = Logger(subsystem: "com.orabrowser.ora", category: "MCP")

@MainActor
final class MCPService: ObservableObject {
    static let shared = MCPService()

    @Published private(set) var port: UInt16?
    @Published private(set) var failure: String?

    private var server: MCPServer?
    private var handler: MCPProtocolHandler?

    private var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }

    // Starts the MCP server and writes server.json, once per app run.
    func start() {
        guard server == nil, !isRunningTests else { return }
        let handler = MCPProtocolHandler(
            version: appVersion,
            callTool: { [weak self] name, arguments, session in
                let sessionName = self?.handler?.sessions[session]?.clientName ?? "agent"
                return await ToolRouter.call(
                    name: name, arguments: arguments, session: session, sessionName: sessionName
                )
            },
            endSession: { session in AgentTabRegistry.shared.endSession(session) }
        )
        self.handler = handler
        let server = MCPServer { request in await handler.handle(request) }
        self.server = server
        let token = ServerInfoFile.loadOrCreateToken()
        Task {
            do {
                let port = try await server.start(token: token)
                let info = ServerInfo(
                    port: port,
                    pid: ProcessInfo.processInfo.processIdentifier,
                    token: token,
                    version: appVersion
                )
                try ServerInfoFile.write(info)
                self.port = port
                logger.info("MCP server listening on 127.0.0.1:\(port, privacy: .public)")
            } catch {
                failure = error.localizedDescription
                logger.error("MCP server did not start: \(error.localizedDescription, privacy: .public)")
            }
        }
    }
}
