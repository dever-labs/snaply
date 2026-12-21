# Technical debt and known gaps

## Missing or simplified today

| Item | Detail | Possible direction |
|---|---|---|
| **No automated tests for the app target** | Only `SnaplyCore` is tested. | A small scripted test app whose windows are driven through the same engine; or UI tests on a self-hosted runner with the permission granted. |
| **Shortcuts are not individually recordable** | One modifier set + fixed keys (1–9, ←/→). | A shortcut recorder and per-action bindings in the config. |
| **Zones above id 9 have no shortcut** | By design of the digit mapping. | Follows from recordable shortcuts. |
| **No profiles per monitor combination** | Each display has its own layout, but the *same* display cannot behave differently depending on what else is connected (home vs. office). See [displays and switching monitors](../08-crosscutting-concepts/displays-and-monitor-switching.md). | Named profiles keyed by the set of connected display UUIDs. |
| **No fixed height** | `fixedWidth` only. | Mirror the column logic for rows if needed. |
| **No "move to other display" action** | Next/previous cycles within the window's display. | Add `.nextDisplay` keeping the zone id. |
| **Editor has no undo** | Cancel discards everything; there is no step-back. | `UndoManager` on the canvas. |
| **Editor has no numeric entry** | Sizes are set by dragging with snapping; exact values need the JSON file. | Inspector fields for the selected zone. |
| **No layout-switch shortcut** | Layouts are chosen from the menu. | Hot keys per layout. |
| **Overlay appears without animation** | Deliberate for now (fewer states). | Short fade once stable. |
| **English only** | Strings are inline. | String catalog. |
| **Menu bar icon is an SF Symbol** | Works, but not distinctive. | Template image matching the app icon. |
| **No crash or diagnostic logging** | Nothing is written anywhere. | Opt-in `os_log` with a "copy diagnostics" menu item. |

## Code-level notes

- `AppDelegate` is the composition root *and* builds the menu (~330 lines). Split the menu builder out if it grows.
- `AXWindow.setFrame` restores `AXEnhancedUserInterface` synchronously; if an app turns out to need a delay before restoring, that is the place.
- `Screens.all()` is recomputed on demand. Cheap today; cache per gesture if profiling ever says otherwise (drag already does).
- Swift 5 language mode. Moving to Swift 6 strict concurrency would mean annotating the app target `@MainActor` and wrapping the Carbon callback.
- Release workflow and cask generator are verified for syntax only until the first real release runs.
