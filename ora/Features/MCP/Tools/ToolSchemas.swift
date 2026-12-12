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
        ] + pageTools + debugTools
    }

    private static var debugTools: [[String: Any]] {
        [
            tool(
                "read_console",
                "Read the tab's console messages and exceptions (last 500).",
                [
                    "tab_id": tabID,
                    "pattern": ["type": "string", "description": "Regex the message must match"],
                    "only_errors": ["type": "boolean"],
                    "clear": ["type": "boolean", "description": "Clear the buffer after reading"],
                    "limit": ["type": "number", "description": "Max messages, newest kept (default 100)"]
                ],
                required: ["tab_id"]
            ),
            tool(
                "read_network",
                "Read the tab's network requests (last 500): method, status, type, url, failure.",
                [
                    "tab_id": tabID,
                    "url_pattern": ["type": "string", "description": "Text the URL must contain"],
                    "clear": ["type": "boolean", "description": "Clear the buffer after reading"],
                    "limit": ["type": "number", "description": "Max requests, newest kept (default 100)"]
                ],
                required: ["tab_id"]
            ),
            tool(
                "file_upload",
                "Set local files on a file input element by ref.",
                [
                    "tab_id": tabID,
                    "ref": ["type": "string"],
                    "paths": ["type": "array", "items": ["type": "string"], "description": "Absolute file paths"]
                ],
                required: ["tab_id", "ref", "paths"]
            )
        ]
    }

    private static var pageTools: [[String: Any]] {
        [
            tool(
                "read_page",
                "Accessibility-style tree of the page with element refs (ref_N).",
                [
                    "tab_id": tabID,
                    "filter": [
                        "type": "string",
                        "enum": ["all", "interactive"],
                        "description": "all includes hidden nodes; interactive lists only controls"
                    ],
                    "depth": ["type": "number", "description": "Max depth (default 15)"],
                    "ref_id": ["type": "string", "description": "Start at this element"],
                    "max_chars": ["type": "number", "description": "Max output length (default 50000)"]
                ],
                required: ["tab_id"]
            ),
            tool(
                "find",
                "Find up to 20 elements whose role, name, text, label, placeholder or href contain the query words.",
                ["tab_id": tabID, "query": ["type": "string"]],
                required: ["tab_id", "query"]
            ),
            tool(
                "get_page_text",
                "Main text of the page (article or main if present, else body).",
                ["tab_id": tabID, "max_chars": ["type": "number", "description": "Max output length (default 50000)"]],
                required: ["tab_id"]
            ),
            tool(
                "form_input",
                "Set the value of an input, textarea, select, checkbox, radio or contenteditable element by ref.",
                [
                    "tab_id": tabID,
                    "ref": ["type": "string"],
                    "value": ["description": "Value; true/false for checkboxes"]
                ],
                required: ["tab_id", "ref", "value"]
            ),
            tool(
                "javascript",
                "Run JavaScript in the page (top-level await allowed); returns the last expression as JSON.",
                ["tab_id": tabID, "code": ["type": "string"]],
                required: ["tab_id", "code"]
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
