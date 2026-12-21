# Runtime: snap by shortcut

```mermaid
sequenceDiagram
    actor User
    participant OS as macOS (Carbon hot keys)
    participant Hot as HotkeyManager
    participant App as AppDelegate
    participant Eng as SnapEngine
    participant AX as AXWindow
    participant Core as SnaplyCore.Geometry

    User->>OS: Ctrl+Opt+2
    OS->>Hot: kEventHotKeyPressed (id 2)
    Hot->>App: onAction(.zone(2))
    App->>App: enabled? trusted? (else show permission window)
    App->>Eng: perform(.zone(2))
    Eng->>AX: focused window of frontmost app, its frame, full screen?
    Eng->>Core: screen(for: frame) = display holding most of the window
    Eng->>Core: place(layout of that display)
    Eng->>Eng: target = zone with id 2
    Eng->>AX: setFrame(target)
    Eng->>Eng: remember pre-snap size
```

## Actions

| Shortcut (default) | Action | Target |
|---|---|---|
| ⌃⌥1 … ⌃⌥9 | `.zone(n)` | Zone with id *n* on the window's display |
| ⌃⌥→ | `.next` | Zone with the next higher id, wrapping; if the window is in no zone, the nearest one |
| ⌃⌥← | `.previous` | The same, downwards |

The same actions are available from the menu under **Snap Focused Window**.

## When nothing happens (a beep)

- No focused standard window (for example the desktop is focused).
- The window is in native full screen.
- The layout on that display has no zone with that id.

## `AXWindow.setFrame` in detail

1. If the app has `AXEnhancedUserInterface` on, switch it off for the duration (it makes Chromium/Electron apps animate into the wrong place) and restore it afterwards.
2. Set **size, position, size**. The first resize may be clipped by the display the window is leaving; after the move the second one is not.
3. Read the frame back. If the size differs from the request by more than 1 pt, the app refused it; ask `Geometry.origin(forActualSize:target:within:)` for a position that centres a too-small window in the zone and pulls a too-large one back on screen.

## Registration

`HotkeyManager.register(modifiers:)` is called whenever the modifiers or the enabled flags change. Rules:

- At least one of ⌃ ⌥ ⌘ is required. Shift alone (or nothing) is refused, because it would capture ordinary typing of digits.
- Each combination is registered separately; those another app already owns are collected and shown in Settings, the rest work.
