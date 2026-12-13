# Fork plan: built-in MCP server and session import

This fork adds two features to Ora:

1. **MCP server inside the app.** Coding agents (Claude Code) control Ora directly. No browser
   extension and no separate hub process.
2. **Session import.** Copy cookies from a Chrome profile or from Safari into one Space.

A Space (`TabContainer`) already isolates cookies and storage: each Space has its own
`WKWebsiteDataStore(forIdentifier: container.id)`. The sidebar already has the Space switcher
(create, rename, delete) and the tab features (pin, favourite, reorder, folders).

## Rules for all fork code

- Fork code lives in `ora/Features/MCP/` and `ora/Features/Importer/Sessions/`. In upstream
  files, add only short hooks. This keeps upstream merges small (see `BRANCHING.md`).
- `project.yml` picks up new Swift files by folder. Run `xcodegen` after you add files.
- Use the project logger, not `print`. Never log a cookie value, a token or a key.
- Build: `xcodebuild build -scheme ora -destination "platform=macOS" -configuration Debug
  -derivedDataPath .build/dd CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO`
- Test: the same command with `test` in place of `build`.
- The app sandbox is off in this fork (the importers read other browsers' files, and the MCP
  server listens on a local port).

---

## Part 1: MCP server (`features/mcp-server`)

### Architecture

```
 Claude Code session (many at once)
   │  stdio (MCP)                      or   HTTP (MCP) directly
   ▼                                        │
 Ora --mcp-stdio   thin relay; starts Ora   │
   │  POST http://127.0.0.1:<port>/mcp      │
   ▼                                        ▼
 Ora.app (one instance)  MCPServer → ToolRouter → AgentPage → WKWebView of a tab
```

- **One browser.** All sessions use the one running Ora. Tabs open in the existing window, in
  the background. A tool never opens a new window when a normal window exists, never activates
  the app and never changes the tab or Space the user is looking at (unless `active: true`).
- **Always there.** Ora keeps running when its last window is closed. If a tool needs a window
  and none is open, open one normal window without activating the app. Add a "Launch at login"
  switch in General settings (`SMAppService.mainApp`; show the error if registration fails).
- **Relay mode.** `Ora.app/Contents/MacOS/Ora --mcp-stdio` does not start the UI. It reads
  `server.json`; if the server does not answer, it runs `open -g` on its own bundle and waits
  up to 15 s. It then copies each JSON-RPC line from stdin to `POST /mcp` and each response to
  stdout. It exits when stdin closes. Decide the mode before `NSApplication` starts.

### Transport

- MCP Streamable HTTP, one endpoint: `POST /mcp`. Answer with `application/json` (no SSE).
  `GET /mcp` answers 405. `DELETE /mcp` ends the session.
- Methods: `initialize`, `notifications/initialized` (202, empty body), `ping`, `tools/list`,
  `tools/call`. An unknown method answers JSON-RPC error -32601.
- `initialize` returns the header `Mcp-Session-Id`. Later requests must send it; an unknown
  id answers 404.
- Listen on `127.0.0.1` only. Default port 47810. If the port is busy, try the next 20 ports.
- `~/.ora-mcp/` (0700) holds `server.json` (0600, written with temp file + rename):
  `{port, pid, token, version}`. Create the token one time (32 random bytes, hex) and keep it
  across restarts, so a client configuration stays valid.

### Security

- Every request needs `Authorization: Bearer <token>`. Compare in constant time. Else 401.
- Reject a request whose `Host` is not `127.0.0.1:<port>` or `localhost:<port>` (403).
- Reject a request that has an `Origin` header (403). Web pages send it; MCP clients do not.
- Limit the request body to 64 MB (file uploads are paths, not bytes).
- A session can act only on tabs it opened. Other tabs are visible in `tabs_context` as
  `owned=false`, with URL and title only.
- Private windows are never visible to the MCP server.

### Tools

Keep names, parameters and result text the same as chrome-mcp where WebKit can do it, so the
agent's habits carry over. The reference is `~/projects/mcp/chrome-mcp`: `PLAN.md`,
`src/hub/tools/schema.rs` (schemas), `src/hub/tools/*.rs` (behaviour and result text) and
`src/hub/js/*.js` (page scripts). Copy the JS files with `cp`; do not retype them.

| Tool | Stage | WebKit implementation |
| --- | --- | --- |
| `spaces_list` | 1 | New. Lists Spaces: id, name, emoji, tab count, active. Replaces `browsers_*`. |
| `tabs_context` | 1 | Session tabs (`owned=true`) and the other tabs (`owned=false`), each with its Space. |
| `tabs_create` | 1 | `{url?, space?, active?}`. `space` is a Space name or id; default is the active Space. |
| `tabs_close` | 1 | Closes a tab the session opened. |
| `navigate` | 1 | `{tab_id, url}` and `back` / `forward` / `reload`, as chrome-mcp. Waits for the load. |
| `get_page_text` | 2 | `text.js` in an isolated `WKContentWorld`. |
| `read_page` | 2 | `prelude.js` + `read_page.js`, isolated world. |
| `find` | 2 | `find.js`, isolated world. |
| `form_input` | 2 | `form_input.js`, isolated world. |
| `javascript` | 2 | `callAsyncJavaScript` in the page world. |
| `computer` | 2 | Screenshot with `takeSnapshot`. Click, type, key, scroll, hover: see below. |
| `read_console` | 2 | Page-world user script at document start wraps `console.*` and error events. |
| `read_network` | 2 | `PerformanceObserver` plus `fetch`/XHR hooks. Same line format as chrome-mcp. |
| `file_upload` | 2 | Read the file in Swift, build a `File` in JS, set `input.files` from a `DataTransfer`. |
| `device` | 3 | Responsive mode (`ora/Features/ResponsiveMode/`): the web view gets a whole-point frame and a `pageZoom` whose CSS viewport is exactly the device size; the window is not resized. |

Not in v1: `browsers_list`, `browser_launch`, `browser_select`.

- **Tab ids** are integers the server gives out (a counter mapped to the tab's UUID).
- **Background tabs must render.** A `WKWebView` that is not in a window does not paint, so
  `takeSnapshot` fails or is blank. Session tabs must stay attached to the window: use the
  warm-tab mechanism (`TabManager.warmTabs`, `BrowserWebContentView`). Prove that a screenshot
  of a tab that is not the active tab works.
- **Input events.** Prefer real `NSEvent`s sent to the web view (`isTrusted` is true), with no
  app activation and no window focus change. If that cannot work for a background tab, fall
  back to JS-dispatched events and say so in the tool result notes of the plan.
- **Agent cursor.** When a session moves, clicks, types or scrolls in a tab, Ora shows an agent
  cursor over that tab's page, so the user can see where the agent works:
  - a native overlay above the web view (AppKit/SwiftUI), not an element in the page, so the
    page cannot see it and it is not in the agent's screenshots;
  - the cursor glides to the target point before the action, shows a short ripple on a click,
    and carries a small label with the session name;
  - it fades out 3 s after the session's last action and never takes mouse events;
  - each tab keeps its own cursor position; it is drawn only while the tab is on screen.
- **Engine boundary.** Tools talk to a small protocol (`AgentPage`: load, evaluate, snapshot,
  input, cookies). Only its WebKit implementation touches `WKWebView`. This keeps a later
  engine change local.

### Files

```
ora/Features/MCP/
  Server/      MCPServer (NWListener, HTTP parse), MCPSession, ServerInfoFile, StdioRelay
  Tools/       ToolRouter, ToolSchemas, one file per tool group
  Engine/      AgentPage protocol, WebKitAgentPage, AgentTabRegistry (tab ids, ownership)
  Buffers/     ConsoleBuffer, NetworkBuffer
  Cursor/      AgentCursorOverlay (view), AgentCursorState (position per tab)
ora/Resources/WebScripts/mcp/   the JS copied from chrome-mcp, plus console and network hooks
```

### Acceptance

Stage 1, with `curl` against a running debug build:

- `initialize` → `tools/list` → `spaces_list` → `tabs_create` in a named Space → `navigate` →
  `tabs_context` → `tabs_close` all answer correctly.
- No token, a wrong `Host` and an `Origin` header are each refused.
- Two sessions cannot touch each other's tabs.
- `echo '<initialize line>' | Ora --mcp-stdio` answers, and starts Ora when it is not running.

Stage 2, against a local HTML fixture page served from a temp folder:

- Screenshot of a background tab is not blank.
- Click on a button runs its handler; typing fills an input; `form_input` sets a value.
- `read_console` shows a `console.error`; `read_network` shows a `fetch` with its status.
- `file_upload` puts a file into an `<input type=file>`.
- With the session tab active, a click shows the agent cursor at the click point, and the
  screenshot the tool returns does not contain it.

---

## Part 2: Session import (`features/session-import`)

### Flow

1. The user opens "Import Sessions…" from the Space's context menu in the sidebar, or from the
   import area in Settings.
2. The user chooses the source (Chrome or Safari), the profile, and the target Space.
3. Ora reads the cookies and writes them into the Space's cookie store
   (`BrowserEngine.shared.makeProfile(identifier: container.id, isPrivate: false).dataStore
   .httpCookieStore`).
4. Ora shows the result: "Imported N cookies into <Space>", or the error.

### Chrome

- Profiles: `~/Library/Application Support/Google/Chrome/Local State`, key
  `profile.info_cache`. Show each profile as `name (user_name)`; the folder is the key
  (`Default`, `Profile 1`, …). Every profile can be a source.
- Cookies: `<profile>/Cookies` (SQLite). Chrome keeps it locked: copy `Cookies`, `Cookies-wal`
  and `Cookies-shm` to a new temp folder (0700), open the copy read-only with the SQLite C API,
  and delete the folder afterwards.
- Columns: `host_key, name, value, encrypted_value, path, expires_utc, is_secure, is_httponly,
  samesite, has_expires`. `expires_utc` is microseconds since 1601-01-01.
- Decrypt `encrypted_value` when it starts with `v10`:
  - password: Keychain generic password, service `Chrome Safe Storage`, account `Chrome`
    (macOS asks the user to allow it);
  - key: PBKDF2-HMAC-SHA1, salt `saltysalt`, 1003 rounds, 16 bytes;
  - AES-128-CBC, IV = 16 space bytes, PKCS7 padding;
  - if `meta.version` ≥ 24, drop the first 32 bytes of the plaintext (SHA-256 of the host).
- Describe the source as data (name, folder, Keychain service and account), so another
  Chromium browser is one more row later.

### Safari

- Default profile: `~/Library/Containers/com.apple.Safari/Data/Library/Cookies/Cookies.binarycookies`.
- Other profiles: one `Cookies.binarycookies` per profile data store under
  `~/Library/Containers/com.apple.Safari/Data/Library/WebKit/WebsiteDataStore/<UUID>/Cookies/`.
  Check the real layout on this Mac. If a profile name cannot be read, show "Profile 1…n".
- These files need Full Disk Access. If the read fails with a permission error, show a message
  with a button that opens System Settings at Privacy → Full Disk Access.
- Parse the `binarycookies` format in Swift (magic `cook`, big-endian page table, little-endian
  cookie records, dates as seconds since 2001-01-01).

### UI rules

- Cancel uses the same box as Import (width, padding, font, radius); it only has no fill.
- Labels and placeholders explain the fields. No hint text under a field.
- Reuse Ora's dialog, button and picker components.

### Files

```
ora/Features/Importer/Sessions/
  Models/      ImportSource, BrowserProfile, ImportedCookie, ImportError
  Services/    ChromeProfileReader, ChromeCookieReader, ChromeCookieDecryptor,
               SafariCookieReader, BinaryCookiesParser, CookieStoreWriter
  Views/       ImportSessionsSheet
oraTests/      ChromeCookieDecryptorTests, BinaryCookiesParserTests
```

### Acceptance

- Unit tests: decrypt a fixed `v10` vector (with and without the 32-byte prefix), Chrome time
  conversion, and a `binarycookies` fixture built in the test.
- The sheet lists every Chrome profile on this Mac.
- After an import into a Space, a site the user is logged in to in that Chrome profile opens
  logged in, in that Space only.

---

## File changes

| File | Change |
| --- | --- |
| `ora/Features/MCP/**` | New: server, relay, tools, engine boundary, buffers |
| `ora/Resources/WebScripts/mcp/*.js` | New: page scripts copied from chrome-mcp, console and network hooks |
| `ora/App/OraApp.swift` | Hook: choose relay or app mode at start; start the MCP server; keep running with no window |
| `ora/Core/BrowserEngine/BrowserPage.swift` | Hook: give the engine boundary access to the web view and user scripts |
| `ora/Features/Tabs/State/TabManager.swift` | Hook: keep session tabs warm; register the window's tab manager |
| `ora/Features/Settings/Sections/GeneralSettingsView.swift` | "Launch at login" switch and the MCP server status |
| `ora/Features/Importer/Sessions/**` | New: sources, readers, decryptor, parser, writer, sheet |
| `ora/Features/Sidebar/Views/BottomOption/ContainerSwitcher.swift` | Hook: "Import Sessions…" in the Space menu |
| `ora/Features/Importer/Views/ImportDataButton.swift` | Hook: open the import sheet |
| `oraTests/*` | New tests for the decryptor, the parser and the MCP request handling |
| `ora/Info/ora.entitlements`, `project.yml` | App sandbox off |
| `BRANCHING.md`, `.gitignore` | Branch rules; ignore `.build/`, `.claude/worktrees/`, `.work/` |
