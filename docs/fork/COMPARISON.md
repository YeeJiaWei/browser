# Ora fork compared with the official Claude in Chrome extension

Date: 2026-12-13. Ora state: branch `develop`.

The "Official" column comes from what is known about the Claude in Chrome extension and from the
`chrome-mcp` plan that was modelled on it. It was not checked against the official documentation
on this date.

## Status words

| Word | Meaning |
| --- | --- |
| Same | Ora does what the official extension does |
| Weaker | Ora has the feature, with a limit |
| Missing | Ora does not have the feature |
| Replaced | Ora solves the same need in a different way |
| Extra | Ora has it, the official extension does not |

## Browser control tools

| Feature | Official Claude in Chrome | Ora fork | Status |
| --- | --- | --- | --- |
| List, open, close tabs | Yes | `tabs_context`, `tabs_create`, `tabs_close` | Same |
| Navigate, back, forward, reload | Yes | `navigate` (`http`, `https`, `about:blank` only) | Same |
| Screenshot and zoom into a region | Yes | `computer` (`screenshot`, `zoom`) | Same |
| Click, double click, triple click, drag | Yes | `computer`, native events (`isTrusted` is true) | Same |
| Type text and press keys | Yes | `computer` (`type`, `key`), native events | Same |
| Scroll and scroll to an element | Yes | `computer` (`scroll`, `scroll_to`) | Same |
| Hover | Yes, trusted event | Script event (`isTrusted` is false) | Weaker |
| Right-click | Yes, trusted event | Script event (`isTrusted` is false) | Weaker |
| Read the page structure | Yes | `read_page` | Same |
| Read the page text | Yes | `get_page_text` | Same |
| Find an element by text | Yes | `find` | Same |
| Find an element by description ("the login button") | Yes, natural language | `find` asks the Haiku model through the `claude` CLI when the text match finds nothing. About 3 s for each model match | Same |
| Fill form fields | Yes | `form_input` | Same |
| Run JavaScript in the page | Yes | `javascript` | Same |
| Read console messages | Yes | `read_console` | Same |
| Read network requests | Yes, with full status | `read_network`. No status for documents and resources, no response bodies | Weaker |
| Upload a file to a file input | Yes | `file_upload`. The `change` event is not trusted | Same |
| Paste an image or screenshot into a page | Yes | No | Missing |
| Several actions in one call (batch) | Yes | `browser_batch`, at most 25 actions | Same |
| Record a GIF of the session | Yes | No | Missing |
| Saved shortcuts and workflows | Yes | No | Missing |
| Resize the browser window | Yes | No, by design | Replaced by `device` |
| Device emulation (iPhone, iPad, custom size) | No | `device` tool, and `device` on `tabs_create`. The window keeps its size | Extra |

## What the user sees while an agent works

| Feature | Official Claude in Chrome | Ora fork | Status |
| --- | --- | --- | --- |
| Tabs of a session in a tab group | Yes, a Chrome tab group | Sidebar group named after the project folder. Lost when Ora restarts | Same, not persistent |
| "Agent is controlling" mark | On the browser | Border on the controlled tab only, in the group colour. Other tabs have no mark | Extra |
| Agent cursor | Yes | Native overlay with the session name. Dims after 3 s, hidden after 60 s idle | Same |
| Agent tabs open in the background | Yes | Yes. `active: true` puts the tab in front | Same |

## Accounts and sessions

| Feature | Official Claude in Chrome | Ora fork | Status |
| --- | --- | --- | --- |
| Separate accounts side by side | One Chrome profile for each extension install | Spaces. `tabs_create` takes a `space` | Extra |
| One install for all accounts | No. The extension is installed in each profile | Yes. The MCP server is part of the app | Extra |
| Import sessions from Chrome (any profile) and Safari | No | Yes, from the Space menu | Extra |
| claude.ai sign-in and plan required | Yes | No | Extra |

## Safety

| Feature | Official Claude in Chrome | Ora fork | Status |
| --- | --- | --- | --- |
| Permission prompt for each site | Yes, the user approves domains | No. A session can open any site in any Space | Missing |
| A session can act only on its own tabs | Yes | Yes | Same |
| Private windows hidden from the agent | Not known | Yes | Extra |
| Agent blocked from the clipboard | Not known | Yes. `cmd+c`, `cmd+x`, `cmd+v` are refused | Extra |
| Agent blocked from `file:` URLs and key folders | Not known | Yes. `~/.ssh`, `~/.aws`, `~/Library` and others are refused for upload | Extra |
| Local server protected | Not applicable | Token, `127.0.0.1` only, `Host` and `Origin` checks | Extra |

## Outside the MCP tools

| Feature | Chrome | Ora fork | Status |
| --- | --- | --- | --- |
| Browser extensions (ad blocker, password manager) | Yes | No. On the upstream roadmap | Missing |
| Page dialogs (`alert`, `confirm`) during an agent run | The agent is told to avoid them | Not tested. A dialog can block a tab until someone answers | Not tested |
| Memory use | Higher | Lower (system WebKit, one app for all Spaces) | Extra |

## Missing features, in the order to build them

1. **Permission for each site or each Space.** This is the only missing item that protects company
   accounts. The smallest version is one switch for each Space: "agents allowed in this Space".
2. **Image paste, GIF recording, saved shortcuts.** Conveniences.
3. **Faster find by description.** Each model match starts the `claude` CLI (about 3 s). A model
   process that stays running, or a decision model (Jev), can make it faster.

## What was checked on screen

Checked with screenshots of the running app on 2026-12-13:

- Responsive mode: iPhone 390×844 and iPad landscape 1180×820, with the window unchanged.
- The border on the controlled tab, also around the device frame, and its removal when the session ends.
- The tab group header and tabs in the sidebar.

Not checked on screen yet:

- The agent cursor (the Mac screen was locked, and Ora hides the cursor when its window is not visible).
- New Tab with the address bar focused, and the Control-Command-R shortcut.
- The group's collapse and close buttons.
- The sidebar after the fix for the group that filled the sidebar.
- The Chrome and Safari import on real data.
