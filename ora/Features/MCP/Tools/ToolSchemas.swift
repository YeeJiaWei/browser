import Foundation

enum ToolSchemas {
    private static let tabID: [String: Any] = ["type": "integer", "description": "Tab id from tabs_create or tabs_context"]

    static var all: [[String: Any]] {
        [
            tool(
                "spaces_list",
                "List Ora's Spaces (each has its own cookies and logins): id, name, emoji, tab count and which one is active.",
                [:]
            ),
            tool(
                "tabs_context",
                "List this session's tabs (owned=true) and the other tabs (owned=false), each with its Space.",
                [:]
            ),
            tool(
                "tabs_create",
                "Open a new tab in the background. It opens in the active Space unless space is given, "
                    + "and does not change the tab the user sees unless active is true. Waits for the page to load.",
                [
                    "url": ["type": "string", "description": "URL to open (default about:blank)"],
                    "space": ["type": "string", "description": "Space name or space_id from spaces_list; default is the active Space"],
                    "active": ["type": "boolean", "description": "Show the tab to the user (default false)"]
                ]
            ),
            tool("tabs_close", "Close a tab this session opened.", ["tab_id": tabID], required: ["tab_id"]),
            tool(
                "navigate",
                "Go to a URL, or back, forward or reload, and wait for the page to load.",
                ["tab_id": tabID, "url": ["type": "string", "description": "URL, or back, forward, reload"]],
                required: ["tab_id", "url"]
            )
        ]
    }

    // Builds one MCP tool definition.
    private static func tool(
        _ name: String,
        _ description: String,
        _ properties: [String: Any],
        required: [String] = []
    ) -> [String: Any] {
        [
            "name": name,
            "description": description,
            "inputSchema": ["type": "object", "properties": properties, "required": required]
        ]
    }
}
