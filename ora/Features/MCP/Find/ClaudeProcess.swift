import Foundation

enum ClaudeProcess {
    private final class TimeoutFlag: @unchecked Sendable {
        var fired = false
    }

    // Runs an executable with input on stdin, returns its stdout and exit status, and kills it after the timeout.
    static func run(
        executable: String, arguments: [String], input: Data, environment: [String: String],
        directory: URL, timeout: TimeInterval
    ) async throws -> (output: Data, status: Int32) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.environment = environment
        process.currentDirectoryURL = directory
        let stdin = Pipe()
        let stdout = Pipe()
        process.standardInput = stdin
        process.standardOutput = stdout
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            throw FindModelFailure.failed
        }
        let flag = TimeoutFlag()
        let timer = Task.detached {
            try await Task.sleep(for: .seconds(timeout))
            if process.isRunning {
                flag.fired = true
                process.terminate()
                try await Task.sleep(for: .seconds(2))
                if process.isRunning { kill(process.processIdentifier, SIGKILL) }
            }
        }
        let writer = Task.detached {
            try? stdin.fileHandleForWriting.write(contentsOf: input)
            try? stdin.fileHandleForWriting.close()
        }
        let reader = Task.detached { stdout.fileHandleForReading.readDataToEndOfFile() }
        let output = await reader.value
        await writer.value
        process.waitUntilExit()
        timer.cancel()
        if Task.isCancelled { throw CancellationError() }
        if flag.fired { throw FindModelFailure.timedOut }
        return (output, process.terminationStatus)
    }
}
