import Foundation
import os

private let logger = Logger(subsystem: "com.orabrowser.ora", category: "MCP")

@MainActor
enum BatchRunner {
    typealias ToolRunner = (String, [String: Any]) async throws -> [ToolContent]

    static let timeLimit: TimeInterval = 180

    // Runs the actions in order through the tool runner and returns the combined result.
    static func run(
        _ request: BatchRequest,
        timeLimit: TimeInterval = BatchRunner.timeLimit,
        now: () -> Date = Date.init,
        runTool: ToolRunner
    ) async -> BatchOutcome {
        let deadline = now().addingTimeInterval(timeLimit)
        var entries: [BatchEntry] = []
        var notRunFrom: Int?
        var timedOut = false
        for (offset, action) in request.actions.enumerated() {
            if offset > 0, now() >= deadline {
                notRunFrom = offset + 1
                timedOut = true
                break
            }
            do {
                entries.append(.succeeded(tool: action.tool, content: try await runTool(action.tool, action.arguments)))
            } catch {
                entries.append(.failed(tool: action.tool, message: error.localizedDescription))
                if request.stopOnError {
                    notRunFrom = offset + 2
                    break
                }
            }
        }
        logger.info("Batch ran \(entries.count, privacy: .public) of \(request.actions.count, privacy: .public) actions")
        return BatchOutcome.assemble(
            entries: entries, notRunFrom: notRunFrom, total: request.actions.count,
            stoppedByTimeLimit: timedOut, stopOnError: request.stopOnError
        )
    }
}
