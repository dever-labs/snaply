# Building blocks: the Snaply app target

| File | Type(s) | Responsibility |
|---|---|---|
| `main.swift` | — | Single-instance guard, creates `NSApplication` with `.accessory` activation policy (no Dock icon). |
| `AppDelegate.swift` | `AppDelegate`, `ActionItem` | Composition root. Owns every other object, holds the current `Config`, builds the menu on demand, applies and persists config changes, watches the config folder, polls the Accessibility trust state. |
| `Platform.swift` | `Screens`, `ResolvedScreen` | `NSScreen` → `ScreenGeometry` (top-left space), stable display UUID, pointer position. |
| | `WindowServer`, `ServerWindow` | On-screen normal windows (id, pid, bounds) from `CGWindowList`. |
| | `Accessibility`, `AXWindow` | Trust check, global AX timeout; find the focused window or the window matching given bounds; `setFrame` with all the workarounds. |
| `SnapEngine.swift` | `SnapEngine`, `SnapAction` | Resolves zones for a display, performs shortcut actions on the focused window, snaps a given window, remembers pre-snap sizes and restores them. |
| `DragSnapController.swift` | `DragSnapController` | State machine for one mouse gesture: find candidates, detect a move, show and update the overlay, snap on release. |
| `HotkeyManager.swift` | `HotkeyManager` | Registers ⟨modifiers⟩+1…9 and ⟨modifiers⟩+←/→ as Carbon hot keys and maps them to `SnapAction`. Reports combinations it could not claim. |
| `Overlay.swift` | `OverlayController`, `OverlayWindow`, `OverlayView`, `ZoneDrawing` | One transparent, click-through, non-activating panel per display that draws zones and highlights the selected ones. Panels are kept between drags and rebuilt when displays change. |
| `ZoneEditor.swift` | `ZoneEditor`, `EditorWindow`, `EditorCanvas` | Full-screen editor over one display plus a floating tool panel. |
| `SettingsView.swift` | `SettingsModel`, `SettingsView` | SwiftUI settings form. Edits go through `SettingsModel.onChange` to `AppDelegate.apply`. |
| `PermissionView.swift` | `PermissionView`, `PermissionActions` | Explains the Accessibility grant; opens System Settings; resets a stale entry. |
| `SystemTiling.swift` | `SystemTiling` | Reads and, on request, switches off macOS' edge-drag tiling preference. |
| `Aliases.swift` | — | Makes `Layout` mean `SnaplyCore.Layout` (SwiftUI has a type of the same name). |

## Ownership and data flow

```mermaid
flowchart LR
    cfg[(config.json)] <--> store[ConfigStore]
    store <--> delegate[AppDelegate<br/>holds Config]
    delegate -- "config" --> engine[SnapEngine]
    delegate -- "config" --> drag[DragSnapController]
    delegate -- "modifiers" --> hotkeys[HotkeyManager]
    delegate -- "config" --> model[SettingsModel]
    model -- "onChange(newConfig)" --> delegate
    editor[ZoneEditor] -- "onFinish(layout)" --> delegate
    hotkeys -- "onAction" --> delegate --> engine
    drag --> engine
```

There is exactly one writer of the config: `AppDelegate.apply(_:persist:)`. Every other component receives a copy (`Config` is a value type) and never mutates shared state.
