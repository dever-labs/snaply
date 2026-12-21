# Concept: error handling and robustness

The reason Snaply exists is that similar tools end up in broken states. This is the catalogue of failure modes and how each is handled.

| Situation | Behaviour | Where |
|---|---|---|
| Target app is busy or hung | AX calls give up after 0.5 s (process-wide timeout). The snap is skipped; nothing is left half-done that a retry would not fix. Drag detection is unaffected because it does not call the app. | `Accessibility.configureTimeout` |
| App positions its window again after mouse-up | Frame is checked 80, 300, 600 and 1000 ms later and re-applied if it drifted. A new mouse press cancels pending checks | `SnapEngine.snap(recheck:)` |
| **macOS' own edge tiling** fires on the same drop (window dragged to a screen edge or the menu bar) | Same re-application wins the window back after the system's animation. Snaply asks once whether to switch off the three macOS drag-tiling options (edge, menu bar, ⌥-drag); the menu and Settings keep warning while any is on | `SnapEngine`, `SystemTiling`, `AppDelegate.offerToDisableSystemTiling` |
| Window has a minimum size larger than the zone | Kept anchored to the zone, shifted to stay on screen | `Geometry.origin(forActualSize:…)` |
| Window is smaller than asked (fixed size, terminal cell rounding) | Centred in the zone | same |
| Chromium / Electron app with enhanced UI on | Flag switched off for the move, then restored | `AXWindow.setFrame` |
| Moving to a display with a different size | Size → position → size | `AXWindow.setFrame` |
| Window in native full screen | Shortcut does nothing (beep) | `SnapEngine.perform` |
| Zone id does not exist in the layout | Beep | `SnapEngine.perform` |
| Overlay left on screen | Cannot persist: it is hidden on every mouse down, on mouse up, when the trigger key is released, when Snaply is disabled, and on display changes | `DragSnapController` |
| Invisible helper window above the real one | All windows under the mouse-down point are candidates | `DragSnapController.update` |
| User resizes instead of moves | Candidate dropped when its size changes | same |
| Display plugged / unplugged mid-drag | Gesture cancelled; next gesture recomputes everything | `AppDelegate.screensChanged` |
| Display changes while the zone editor is open | Editor reopens with the unsaved zones; if its display is gone, asks whether to save them | `AppDelegate.screensChanged`, `ZoneEditor.detach` |
| `config.json` invalid | Last good config stays active; file untouched; error shown. Before a later save replaces it, it is copied to `config.invalid-<timestamp>.json` | `ConfigStore.load`, `ConfigStore.backUpCurrentFile`, `AppDelegate.apply` |
| `config.json` saved in place by an editor (no file replace) | Detected: the file itself is watched as well as its folder | `ConfigWatcher` |
| Shortcut pressed right after a drag snap | Pending follow-up checks from the drag are dropped, so the window is not pulled back | `SnapEngine.snap` |
| `config.json` has odd but parseable values | Repaired by `sanitized()` | `Config.sanitized` |
| Config cannot be saved | Message shown in Settings; in-memory config still applies | `AppDelegate.apply` |
| Shortcut owned by another app | Others still registered; failures listed in Settings | `HotkeyManager.register` |
| Shortcut modifiers would capture typing | Refused; shortcuts off with an explanation | `HotkeyManager.isUsable` |
| Accessibility not granted | Permission window; shortcuts open it instead of failing silently | `AppDelegate.perform` |
| Accessibility revoked while running | Detected within 1.5 s; monitors removed; icon dimmed | trust timer |
| Stale Accessibility entry after an update | *Reset Entry* button | `PermissionActions.resetEntry` |
| Second copy launched | Exits immediately | `main.swift` |
| Many windows snapped over a long session | Size memory pruned to windows that still exist once it exceeds 48 entries | `SnapEngine.pruneMemory` |

## Principles

- **Idempotent operations.** Snapping the same window to the same zone twice is harmless; a failed snap can simply be repeated.
- **No optimistic state.** After setting a frame, the actual frame is read back and that is what gets remembered.
- **Timeouts over spinners.** Nothing on the main thread waits on another process for more than 0.5 s per call.
- **Beep, do not crash.** There are no `fatalError`s on runtime paths (only in unused `init(coder:)` stubs), and no force unwraps of external data.
