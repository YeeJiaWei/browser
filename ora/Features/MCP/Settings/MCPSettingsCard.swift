import AppKit
import SwiftUI

struct MCPSettingsCard: View {
    @StateObject private var launchAtLogin = LaunchAtLogin()
    @ObservedObject private var service = MCPService.shared

    // Shows the Launch at login switch and the MCP server status.
    var body: some View {
        SettingsCard(header: "MCP Server") {
            Toggle("Launch at login", isOn: Binding(
                get: { launchAtLogin.isEnabled },
                set: { launchAtLogin.setEnabled($0) }
            ))
            if let problem = launchAtLogin.problem {
                Text(problem)
                    .font(.caption)
                    .foregroundColor(.red)
            }

            HStack {
                Text("Status")
                Spacer()
                Text(statusText)
                    .foregroundColor(service.failure == nil ? .secondary : .red)
            }

            HStack {
                Text("Claude Code")
                Spacer()
                Button("Copy Setup Command") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(setupCommand, forType: .string)
                }
            }
        }
    }

    private var statusText: String {
        if let failure = service.failure { return failure }
        if let port = service.port { return "Listening on 127.0.0.1:\(port)" }
        return "Starting…"
    }

    private var setupCommand: String {
        let executable = Bundle.main.executableURL?.path ?? "/Applications/Ora.app/Contents/MacOS/Ora"
        return "claude mcp add --scope user ora -- \"\(executable)\" \(StdioRelay.flag)"
    }
}
