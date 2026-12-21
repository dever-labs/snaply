# Runtime: startup and the Accessibility permission

```mermaid
sequenceDiagram
    participant OS as macOS
    participant Main as main.swift
    participant App as AppDelegate
    participant Store as ConfigStore
    participant Drag as DragSnapController
    participant Hot as HotkeyManager

    OS->>Main: launch
    Main->>Main: another instance running? then exit
    Main->>App: applicationDidFinishLaunching
    App->>App: set AX messaging timeout (0.5 s)
    App->>App: create status item and menu
    App->>Store: load()
    alt no file
        Store-->>App: .missing(defaults)
        App->>Store: save(defaults)
    else valid
        Store-->>App: .loaded(config)
    else broken
        Store-->>App: .invalid(message)
        App->>App: run on defaults, remember the message
    end
    App->>Hot: register(modifiers)
    App->>App: watch config folder
    App->>OS: AXIsProcessTrusted()?
    alt trusted
        App->>Drag: start() (install event monitors)
    else not trusted
        App->>App: show permission window, dim icon
    end
    loop every 1.5 s
        App->>OS: AXIsProcessTrusted()?
        Note over App,Drag: on change: start or stop the drag monitor,<br/>close the permission window
    end
```

## Why poll the trust state

macOS sends no reliable notification when Accessibility access is granted or revoked. `AXIsProcessTrusted()` is a cheap local check, so Snaply asks every 1.5 s. This lets the permission window close by itself the moment the switch is flipped, and lets the app stop cleanly if access is withdrawn.

## The permission window

Buttons:

| Button | What it does |
|---|---|
| **Open Accessibility Settings** | Calls `AXIsProcessTrustedWithOptions(prompt)` so macOS adds Snaply to the list, then opens the Accessibility pane. |
| **Reset Entry** | Runs `tccutil reset Accessibility com.deverlabs.snaply`, then the same as above. For the case where Snaply is shown as enabled but macOS still refuses: the entry belongs to an older build with a different signature. |
| **Quit Snaply** | Terminates. |

Shortcuts are registered even without the permission (Carbon needs none); pressing one while untrusted brings up the permission window instead of failing silently.

## Launching a second time

`main.swift` exits immediately if another process with the same bundle id exists. Opening the app from Finder while it runs is routed by macOS to the running instance (`applicationShouldHandleReopen`), which shows Settings.
