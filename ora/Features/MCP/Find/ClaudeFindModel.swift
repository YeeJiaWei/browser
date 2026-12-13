import Foundation
import OSLog

private let logger = Logger(subsystem: "com.orabrowser.ora", category: "MCP")

enum ClaudeFindModel {
    static let timeout: TimeInterval = 45

    // Returns the arguments of the claude command: print mode, haiku, no tools, no MCP servers, nothing saved.
    static func arguments() -> [String] {
        [
            "-p", "--model", "haiku", "--tools", "", "--safe-mode", "--strict-mcp-config",
            "--disable-slash-commands", "--no-session-persistence", "--output-format", "json",
            "--json-schema", FindPrompt.schema, "--system-prompt", FindPrompt.systemPrompt
        ]
    }

    // Returns the minimal environment the child gets.
    static func environment() -> [String: String] {
        [
            "HOME": NSHomeDirectory(), "USER": NSUserName(),
            "PATH": "/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin",
            "TMPDIR": NSTemporaryDirectory(), "LANG": "en_US.UTF-8"
        ]
    }

    // Asks the claude command-line tool which candidates match a description.
    static func match(description: String, candidates: [FindCandidate]) async throws -> [FindMatch] {
        let started = Date()
        do {
            let matches = try await runCLI(description: description, candidates: candidates)
            logger.info("""
            Find model answered in \(Date().timeIntervalSince(started), format: .fixed(precision: 1), privacy: .public) s \
            for \(candidates.count, privacy: .public) candidates, \(matches.count, privacy: .public) matches
            """)
            return matches
        } catch let failure as FindModelFailure {
            logger.info("Find model failed: \(String(describing: failure), privacy: .public)")
            throw failure
        }
    }

    // Starts the CLI in a new empty folder, feeds the prompt on stdin and parses the answer.
    private static func runCLI(description: String, candidates: [FindCandidate]) async throws -> [FindMatch] {
        let override = UserDefaults.standard.string(forKey: ClaudeLocator.overrideKey)
        guard let executable = ClaudeLocator.locate(
            override: override, home: NSHomeDirectory(),
            isExecutable: { FileManager.default.isExecutableFile(atPath: $0) }
        ) else {
            throw FindModelFailure.cliMissing
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ora-find-\(UUID().uuidString)")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            throw FindModelFailure.failed
        }
        defer { try? FileManager.default.removeItem(at: folder) }
        let message = FindPrompt.userMessage(description: description, candidates: candidates)
        let result = try await ClaudeProcess.run(
            executable: executable, arguments: arguments(), input: Data(message.utf8),
            environment: environment(), directory: folder, timeout: timeout
        )
        return try ClaudeOutputParser.parse(result.output, exitStatus: result.status)
    }
}
