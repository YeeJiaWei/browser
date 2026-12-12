import Foundation

@main
enum OraEntryPoint {
    // Runs the stdio relay for --mcp-stdio, else starts the app.
    static func main() {
        if CommandLine.arguments.contains(StdioRelay.flag) {
            StdioRelay.run()
        }
        OraApp.main()
    }
}
