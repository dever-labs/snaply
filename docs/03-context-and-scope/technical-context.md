# Technical context

The operating system interfaces Snaply uses, and what each needs.

```mermaid
flowchart TB
    subgraph Snaply
        drag[DragSnapController]
        hot[HotkeyManager]
        eng[SnapEngine]
        ui[Menu, Settings, Editor, Overlay]
        store[ConfigStore]
    end

    nsevent[NSEvent global monitor]
    cg[CGWindowList<br/>window server]
    ax[Accessibility API<br/>AXUIElement]
    carbon[Carbon hot keys]
    sm[SMAppService]
    tcc[TCC<br/>privacy database]
    fs[(~/Library/Application Support/Snaply)]

    nsevent -- "mouse down / dragged / up, modifier changes<br/>(observe only)" --> drag
    drag -- "which windows are where" --> cg
    drag --> eng
    hot --> eng
    carbon -- "hot key pressed" --> hot
    eng -- "get / set position and size" --> ax
    ax -. "allowed only if granted" .- tcc
    ui -- "register login item" --> sm
    store <--> fs
```

| Interface | Used for | Permission | Notes |
|---|---|---|---|
| `NSEvent.addGlobalMonitorForEvents` | Seeing mouse drags and modifier keys in other apps | Accessibility (for the modifier events) | Read-only copy of events. Cannot block or modify input. |
| `CGWindowListCopyWindowInfo` | Window id, owner pid, bounds, layer | None (window titles are never requested, so no Screen Recording) | Answered by the window server, never blocks on the target app. |
| `AXUIElement*` | Reading and setting a window's position and size; finding the focused window | **Accessibility** | Synchronous IPC to the target app; 0.5 s timeout. |
| Carbon `RegisterEventHotKey` | Global shortcuts | None | Only the registered combinations are delivered. |
| `SMAppService.mainApp` | Launch at login | None (visible under Login Items) | |
| `tccutil reset Accessibility com.deverlabs.snaply` | "Reset Entry" button when a stale grant blocks the app | None | Affects only Snaply's own entry. |
| `CFPreferences` for `com.apple.WindowManager` | Reading whether macOS drag tiling is on; switching it off when the user chooses *Turn Off* | None | Only the keys `EnableTilingByEdgeDrag`, `EnableTopTilingByEdgeDrag` and `EnableTilingOptionAccelerator`. |
| File system | `config.json` | None | Watched with a `DispatchSource` on the folder. |

No sockets, no XPC services of its own, no helper processes, no private APIs.
