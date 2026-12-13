import Foundation

enum ToolSchemas {
    private static let tabID: [String: Any] = ["type": "integer", "description": "Tab id from tabs_create or tabs_context"]
    private static let deviceProperties: [String: Any] = [
        "device": ["type": "string", "enum": DeviceRequest.deviceNames],
        "width": ["type": "integer", "minimum": 200, "maximum": 4000, "description": "Custom width in CSS px"],
        "height": ["type": "integer", "minimum": 200, "maximum": 4000, "description": "Custom height in CSS px"],
        "orientation": [
            "type": "string", "enum": ["portrait", "landscape"], "description": "landscape swaps width and height"
        ]
    ]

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
                    + "and does not change the tab the user sees unless active is true. Waits for the page to load. "
                    + "Optionally open it as a device, as the device tool does.",
                [
                    "url": ["type": "string", "description": "URL to open (default about:blank)"],
                    "space": ["type": "string", "description": "Space name or space_id from spaces_list; default is the active Space"],
                    "active": ["type": "boolean", "description": "Show the tab to the user (default false)"]
                ].merging(deviceProperties) { $1 }
            ),
            tool("tabs_close", "Close a tab this session opened.", ["tab_id": tabID], required: ["tab_id"]),
            tool(
                "navigate",
                "Go to a URL, or back, forward or reload, and wait for the page to load.",
                ["tab_id": tabID, "url": ["type": "string", "description": "URL, or back, forward, reload"]],
                required: ["tab_id", "url"]
            ),
            tool(
                "device",
                "Show a tab as a phone or tablet without resizing the window: iphone (390x844), ipad (820x1180), "
                    + "or desktop (leaves the mode). width and height set a custom size. Reloads the page and waits. "
                    + "The device pixel ratio is not the device's and touch events are not emulated.",
                ["tab_id": tabID].merging(deviceProperties) { $1 },
                required: ["tab_id", "device"]
            )
        ] + pageTools + debugTools + [computerTool, batchTool]
    }

    private static var computerTool: [String: Any] {
        let pair: [String: Any] = ["type": "array", "items": ["type": "number"], "minItems": 2, "maxItems": 2]
        let actions = [
            "left_click", "right_click", "double_click", "triple_click", "hover", "left_click_drag",
            "type", "key", "scroll", "scroll_to", "screenshot", "zoom", "wait"
        ]
        return tool(
            "computer",
            "Mouse, keyboard and screenshots on a tab. "
                + "Coordinates are CSS pixels of the viewport, as in the screenshot. "
                + "Input goes to the tab in the background; the user's tab, window and mouse pointer do not change.",
            [
                "tab_id": tabID,
                "action": ["type": "string", "enum": actions],
                "coordinate": pair.merging(["description": "[x, y]"]) { $1 },
                "start_coordinate": pair.merging(["description": "[x, y] where a drag starts"]) { $1 },
                "ref": [
                    "type": "string",
                    "description": "Element ref (ref_N) from read_page or find, instead of a coordinate"
                ],
                "text": [
                    "type": "string",
                    "description": "Text to type, or keys for key (space-separated, e.g. \"cmd+a Backspace\")"
                ],
                "modifiers": [
                    "type": "string",
                    "description": "Modifier keys for clicks, e.g. \"shift\" or \"cmd+shift\""
                ],
                "scroll_direction": ["type": "string", "enum": ["up", "down", "left", "right"]],
                "scroll_amount": ["type": "number", "description": "Scroll ticks (default 3)"],
                "duration": ["type": "number", "description": "Seconds to wait (max 10)"],
                "region": [
                    "type": "array", "items": ["type": "number"], "minItems": 4, "maxItems": 4,
                    "description": "[x0, y0, x1, y1] for zoom"
                ],
                "repeat": ["type": "number", "description": "Times to repeat key (default 1)"],
                "scale": ["type": "number", "description": "Screenshot scale 0.1-1 (default 1)"]
            ],
            required: ["tab_id", "action"]
        )
    }

    private static var batchTool: [String: Any] {
        tool(
            BatchRequest.toolName,
            "Run several tool calls in order in one request, for steps that need no decision between them, "
                + "for example click, type, key, screenshot. Each action is {\"tool\", \"arguments\"}, exactly as one tool call "
                + "would send it; 1 to \(BatchRequest.maxActions) actions, and a batch cannot contain a batch. "
                + "The whole request is checked before anything runs. Each action's result is one block "
                + "starting with [n] and the tool name. With stop_on_error true (default) the batch stops at the "
                + "first failed action and lists the actions not run; with false it continues and fails only if "
                + "every action failed. Only the last \(BatchOutcome.keptImages) images of the batch are returned; "
                + "earlier ones are replaced by a text note. The batch stops after 180 seconds.",
            [
                "actions": [
                    "type": "array", "minItems": 1, "maxItems": BatchRequest.maxActions,
                    "items": [
                        "type": "object",
                        "properties": [
                            "tool": ["type": "string", "description": "Name of the tool to run"],
                            "arguments": ["type": "object", "description": "Arguments for that tool (default {})"]
                        ],
                        "required": ["tool"]
                    ]
                ],
                "stop_on_error": ["type": "boolean", "description": "Stop at the first failed action (default true)"]
            ],
            required: ["actions"]
        )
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
                "Find up to 20 elements whose role, name, text, label, placeholder or href contain the query words. " +
                    "If none match, a description match asks the haiku model, through the claude command-line tool, " +
                    "which elements fit (up to 5, best first). It takes a few seconds and sends the page's element labels to the model.",
                [
                    "tab_id": tabID,
                    "query": ["type": "string", "description": "Words to match, or a description such as \"the sign in button\""],
                    "mode": [
                        "type": "string", "enum": ["auto", "text", "model"],
                        "description": "auto (default): word match first, description match if nothing matches. " +
                            "text: word match only. model: description match only."
                    ]
                ],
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
