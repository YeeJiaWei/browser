import Foundation

@main
enum OraEntryPoint {
    // Runs the stdio relay for --mcp-stdio, else starts the app unless another Ora already runs.
    static func main() {
        if CommandLine.arguments.contains(StdioRelay.flag) {
            StdioRelay.run()
        }
        SingleInstance.enforce()
        OraApp.main()
    }
}
