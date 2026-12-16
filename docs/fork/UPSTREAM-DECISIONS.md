# Upstream decisions the fork changes

Each entry is a behaviour that upstream chose on purpose and that the fork does differently.
Read this file before an upstream merge.

## Tab selected after closing the active tab

| | |
| --- | --- |
| Upstream behaviour | Selects the most recently used loaded tab in the space, not a tab next to the closed one. |
| Evidence | `6f43858` (2025-07-17, log line "Switching to next most recent tab"), `f27d6b5` (2025-07-28, loaded tabs only). No issue or PR discusses it. |
| Fork behaviour | Selects the tab below the closed tab in the sidebar list; if there is none, the tab above. |
| Reason | The selection jumped around the sidebar; the user wants the neighbour, as in Chrome and Safari. |
| Fork change | `features/close-tab-selects-sibling`. Code: `NextTabChoice.swift`, `TabManager+NextTab.swift`. |
| Decided | 2026-12-16 |
