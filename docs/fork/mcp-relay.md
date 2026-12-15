# MCP connection across browser updates

Each Claude session starts its own relay process. The relay passes each request to the one MCP server inside the running Ora app. The tools must run inside the browser, because the tabs and web views exist only in that process. The relay can stay up while the browser restarts, so Claude never has to reconnect.

## Today

![A Claude session talks to Ora through the stdio relay; the identity check fails after an install](../svg/fork/mcp-relay/connection-today.svg)

Problems:

- **An install breaks open sessions.** `ServerIdentity.verify` accepts the browser only when its executable is the same file as the relay's own executable. The relay reads its own path again on every call. The install moved the old bundle away, so the paths differed and every call answered "Ora is not answering". Each session then needed `/mcp` to reconnect.
- **Every relay is the full Ora binary.** Each one takes 7–14 MB. 17 open Claude sessions held about 145 MB. None of them was leaked: each relay ends when its Claude session closes (`StdioRelay.swift:15`).
- **Every new Claude session starts Ora.** The relay finds the browser at start (`StdioRelay.swift:10`), so a session that never uses the browser still starts Ora in the background.

## Proposed

![Proposed: a small Rust relay answers start-up from tools.json, contacts Ora only on the first tool call, accepts it by bundle ID and reconnects after a restart](../svg/fork/mcp-relay/connection-proposed.svg)

| Mark | Change | Where |
| --- | --- | --- |
| ① | Replace the relay with a small Rust helper, `ora-mcp`, in `Ora.app/Contents/Helpers/`. | new crate, build step |
| ② | Answer `initialize` and `tools/list` from a `tools.json` file in the bundle. Contact Ora only on the first tool call. | build step makes `tools.json` from `ToolSchemas.swift` |
| ③ | Accept the browser by bundle ID `com.orabrowser.app`, a live pid and the listening port, not by file path. If Ora is not running, start it with `open -g` and wait. | `ora-mcp` |
| ④ | Install the new build at the same path, without moving the old bundle away. Quit Ora without the quit confirmation dialog first. | install steps |

Results:

- A change to the browser (UI and UI logic) never needs `/mcp`. While Ora restarts, a call waits, then the relay reconnects and retries once.
- A Claude session that never uses the browser does not start Ora.
- Each session costs about 2 MB in place of 7–14 MB.
- The agent sees no change. The tools are always listed, and Claude Code loads their full definitions only when it needs them.
- A change to the relay itself reaches only the sessions that start after the install.

### Relay size, measured

Each test relay makes one HTTP call to Ora, then waits on stdin (2026-12-15, Apple silicon).

| Relay | Memory (RSS) per session |
| --- | --- |
| Today: full Ora binary with `--mcp-stdio` | 7–14 MB |
| Swift CLI, Foundation and URLSession | 12 MB |
| Rust, standard library only | 2 MB |

### Language: Rust

| Criterion | Rust | Swift helper |
| --- | --- | --- |
| Size | 2 MB | 12 MB (URLSession loads the network stack) |
| System access | `libc` crate covers `proc_pidpath` and `proc_pidinfo` | native |
| Shared code | the `server.json` format and the identity check exist twice; one test covers them | can share the app's source files |
| Build | `cargo build` for arm64 and x86_64, joined with `lipo`, in a build step | one more Xcode target |

Rust wins on size, which every open Claude session pays. The duplicated part is small and rarely changes.

## Options not chosen

- **Connect Claude Code to Ora over HTTP, with no relay.** Claude Code would hold the connection itself and read the token with `headersHelper`. Claude Code retries a dropped HTTP server up to 5 times with backoff from 1 s. After that, the server shows as failed until `/mcp`. A browser restart longer than that window needs a reconnect. Ora would also not start on its own, and sessions would lose their project folder names in Ora.
- **A relay that exits when idle.** Claude Code marks a stdio server as failed when its process exits, so this needs `/mcp` too.

## Plan

Branch `features/mcp-rust-relay`:

1. Add the `ora-mcp` crate: relay, lazy start, check by bundle ID, retry after a restart.
2. Add the build steps: universal `ora-mcp` in `Contents/Helpers/`, and `tools.json` from `ToolSchemas.swift`.
3. Keep `--mcp-stdio` in the app for a while as a fallback.
4. Add the install fix ④.
5. After the install, change the `ora` MCP entry to `/Applications/Ora.app/Contents/Helpers/ora-mcp` one time. The sessions open at that moment need one last `/mcp` reconnect.
