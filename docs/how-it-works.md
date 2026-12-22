# How it works

Snaply is a menu bar agent. It watches for two things — a window being dragged, and a shortcut — and in almost every case ends by setting one window's position and size. (The exception is a shortcut that switches a display's layout.)

## The ideas the design rests on

Snaply exists because similar tools end up in broken states. Five ideas keep it out of them.

**1. Observe input, never intercept it.** Mouse and modifier events come from an `NSEvent` global monitor, which hands Snaply a *copy* after the event was delivered. There is no event tap in the input path, so Snaply cannot add latency or swallow a click, and there is no tap for macOS to disable when the app is slow — a common cause of "the tool stopped responding". The price: Snaply cannot suppress what macOS itself does with the same drag (see [macOS' own tiling](#macos-own-tiling)).

**2. Detect a moving window from the window server, not from the app.** A mouse drag may be a text selection, a slider or a resize. Instead of asking the dragged app (which is busy handling the drag, or hung), Snaply asks the window server (`CGWindowList`) where the windows under the pointer are and compares with where they were at mouse-down: origin changed and size unchanged means *moved*. This works with any app, including custom title bars, needs no private API, and a hung app cannot stall it.

**3. Shortcuts through the system.** Carbon hot keys: macOS matches the registered combinations and tells Snaply. Snaply never sees ordinary typing, the key is consumed so the focused app does not also get it, and no permission is needed.

**4. Pure core, thin shell.** Every decision — where a zone lands in points, which zone the pointer selects, what to do with a window that refuses its size, how to repair a config file — is a pure function in `SnaplyCore`, with unit tests. The app code only translates between macOS and those functions, and is checked by end-to-end tests that drive a real window on each supported macOS version.

**5. No long-lived derived state, and fail soft.** Screens and zone frames are recomputed from `NSScreen` and the config each time they are needed, so nothing can go stale when displays change or the Dock moves. The only state kept across gestures is the pre-snap size of snapped windows. When something is wrong (bad config, missing permission, a shortcut owned by another app) Snaply keeps working with what it has and says why.

It is native Swift with no third-party dependencies: a background agent that holds Accessibility access should be small and auditable.

## Modules

```mermaid
flowchart TB
    subgraph app["Snaply (app target: AppKit + SwiftUI)"]
        delegate[AppDelegate<br/>owns everything, menu, config]
        drag[DragSnapController]
        hotkeys[HotkeyManager]
        engine[SnapEngine]
        overlay[OverlayController]
        editor[ZoneEditor]
        platform[Platform<br/>Screens · WindowServer · AXWindow]
    end
    subgraph core["SnaplyCore (Foundation + CoreGraphics only)"]
        models[Zone · Layout · Config]
        geometry[Geometry · EditorGeometry · EditHistory]
        shortcuts[Shortcuts]
        store[ConfigStore · ConfigWatcher]
        templates[Templates]
        log[DiagnosticLog · AccessStatus]
    end
    delegate --> drag & hotkeys & engine & editor
    drag --> engine & overlay & platform
    engine --> platform
    app --> core
```

| Where | What |
|---|---|
| `Sources/SnaplyCore` | Data model, all geometry, which keys do what (`Shortcuts.swift`), the editor's rules and undo history, config load / save / repair / watch, layout templates, the diagnostic log file. No UI, no OS services. Unit tested. |
| `Sources/Snaply/Platform.swift` | The only file that talks to Accessibility and the window list. |
| `Sources/Snaply/DragSnapController.swift` | State machine for one mouse gesture. |
| `Sources/Snaply/SnapEngine.swift` | Resolves zones for a display, snaps a window, remembers and restores pre-snap sizes. |
| `Sources/Snaply/HotkeyManager.swift` | Registers the shortcuts, reports the ones another app owns. |
| `Sources/Snaply/Overlay.swift`, `ZoneEditor.swift` | The zone overlay during a drag; the full-screen editor. |
| `Sources/Snaply/SettingsView.swift`, `PermissionView.swift` | The Settings window, including the shortcut recorder; the permission window. |
| `Sources/Snaply/Diagnostics.swift` | Writes to the opt-in log and builds the **Copy Diagnostics** report. |
| `Sources/Snaply/AppDelegate.swift` | Composition root. Holds the one authoritative `Config`; `apply(_:persist:)` is the only place it changes. |
| `Sources/SnaplyMain` | The executable: one line that starts the app. The app code is a library (`SnaplyApp`, in `Sources/Snaply`) so tests can load it. |

The rule: if it can be written without importing AppKit, it belongs in `SnaplyCore` and gets a test.

## Drag to snap

```mermaid
sequenceDiagram
    actor User
    participant Drag as DragSnapController
    participant WS as Window server
    participant Ov as Overlay
    participant AX as Accessibility

    User->>Drag: mouse down
    Drag->>WS: windows under the pointer, with bounds
    loop while dragging, at most once per frame
        Drag->>WS: where are they now?
        Note over Drag: origin changed, size same = moving<br/>size changed = a resize, drop it<br/>pointer moved 24 pt, nothing followed = not a window drag, stop
    end
    alt trigger key held
        Drag->>Ov: show zones, highlight the one under the pointer
    else drop targets on
        Drag->>Ov: show a target per zone, the whole zone once the pointer is on its target
    else released
        Drag->>Ov: hide
    end
    User->>Drag: mouse up over a zone
    Drag->>AX: set the window's frame
    Note over Drag,AX: checked again 80, 300, 600 and 1000 ms later,<br/>re-applied if something moved it
```

Things worth knowing:

- **Zones appear on the first frame of the move.** Candidates are noted at mouse-down, the overlay windows are kept between drags, and giving a snapped window its old size back is queued until after the zones are drawn.
- **A resize during a drag is done once.** macOS clips a resize at the display edge, and during a drag an app is behind on where its window is: a resize puts the window back at that older position. So a window leaving a zone gets its old size back once, when it starts to move; whatever did not fit (a zone at the right or bottom edge) is restored after the drop, not by retrying under the pointer.
- **Other drags cost almost nothing.** Each mouse press is one window-list query. Sampling continues only while the trigger key is held or a snapped window is under the pointer, and stops once the pointer has moved 24 pt without a window following.
- **All windows under the pointer are candidates,** so an invisible helper window on top of the real one does not defeat detection.
- **Dropping on a border spans both zones.** The selected zones are the smallest zone under the pointer plus any zone within a few points of it; the window gets their bounding rectangle.
- **Drop targets are the keyless way to snap.** With `dropTargets` on, a drag without the trigger key shows a rectangle in the middle of each zone. It scales with the zone alone, half its width and 40 % of its height, so it is equally easy to hit on any display, and at least 120 × 80 pt where the zone has room. Only a drop with the pointer on one snaps, so ordinary window moves stay ordinary. A target the pointer was already on when the drag began does not count until the pointer has left it: nudging a window whose title bar sits on a target must not snap it. This mode samples the window list on every drag, like `requireModifier: false`.
- **The rechecks after release** exist because some apps (and macOS itself) position the window once more when the button comes up. A new mouse press or a new snap cancels pending rechecks.
- **Accessibility is used only at mouse-up.** Mapping the window server's window to an Accessibility element is done by owner process and frame (falling back to the app's focused window), which avoids a private API. Two windows of one app with identical frames could be confused; the result would be snapping its twin.

### macOS' own tiling

Since macOS 15 the system tiles a window dragged to a screen edge or the menu bar, and shows a tiling preview while ⌥ is held. Snaply only observes events and cannot switch that off per drag, so both react to the same drop: the window briefly jumps before Snaply's recheck wins it back. The clean fix is to turn the three macOS drag triggers off. Snaply offers that once after Accessibility is granted, and the menu and Settings keep a **Turn Off** button while any is on. Keyboard tiling and the green window button are unaffected. This is also why the default trigger key is ⇧ and not ⌥.

## Snap by shortcut

⌃⌥1…9 sends the focused window to the zone with that number on the display holding most of the window; ⌃⌥→ / ⌃⌥← go to the next / previous zone, wrapping. A beep means there is no focused standard window, it is in full screen, or the layout has no zone with that number. ⌃⌥↓ / ⌃⌥↑ send it to the next / previous display ([details](zones-and-displays.md#moving-a-window-between-displays)).

Two kinds of action change the config instead of a window: **Next Layout** and a shortcut for one layout switch the layout of the display holding the focused window, exactly as picking it from the menu does. The display's new zones are then shown for just under a second, unless a drag is showing zones already.

Which keys do what is decided in `SnaplyCore` (`Shortcuts.swift`): the defaults follow from the modifier set, and entries in `shortcuts` replace or remove them, and no key press is ever given to two actions: a default gives way to a recorded shortcut on the same keys. `HotkeyManager` only registers the resulting list. The default display shortcuts are left out while a single display is connected, and the list is rebuilt when displays change. While Settings records a shortcut, all of them are unregistered so the keys reach the recorder.

- At least one of ⌃ ⌥ ⌘ is required; ⇧ alone would capture typed digits.
- Each combination is registered separately. Those another app already owns are listed in Settings; the rest work.
- Keys are physical positions, so "1" is the same key on every keyboard layout.

### Setting a window's frame

1. If the app has `AXEnhancedUserInterface` on, switch it off for the move and restore it afterwards (it makes Chromium and Electron apps animate into the wrong place).
2. Set **size, position, size**: the first resize may be clipped by the display the window is leaving.
3. Read the frame back. If the app refused the size (minimum or fixed size), keep the window anchored to the zone and on screen: a too-small window is centred, a too-large one pulled back.

## From a zone to points on screen

Zones are stored as fractions (0…1) of a display's *usable* area — without menu bar and Dock — measured from the top-left. So a layout adapts by itself to another resolution or a moved Dock.

```
area  = usable area inset by gap/2
frame = (area.origin + zone × area.size) inset by gap/2, edges rounded to whole points
```

That gives exactly `gap` points between neighbouring zones and at the display edges. Rounding the four edges, not origin and size, keeps neighbours flush on odd-sized displays.

AppKit measures from the bottom-left, Accessibility and the window list from the top-left. All logic uses the top-left space; the flip happens once, in `Platform.swift`.

## Startup and the permission

On launch Snaply exits if another copy runs, loads the config, registers shortcuts, and checks Accessibility. macOS sends no reliable notification when the permission changes, so Snaply asks `AXIsProcessTrusted()` every 1.5 s — a cheap local call. That lets the permission window close by itself when access is granted, and lets Snaply stop cleanly if it is withdrawn.

macOS ties the permission to the app's code signature. After an update with a different signature the switch in System Settings still looks on but access is refused. **Reset Entry** in the permission window runs `tccutil reset Accessibility com.deverlabs.snaply` so the app can be added afresh. See [releasing](releasing.md#signing) for how to avoid this.

A copy that is already running can also lose access while `AXIsProcessTrusted()` keeps answering yes, for example when the app was replaced underneath it. The answer alone is therefore not trusted: every Accessibility call reports its result, and a refusal for lack of access (`kAXErrorAPIDisabled`) marks access as stale. One harmless call (the focused application) is also made at launch, after wake, and every 30 s. When access is stale the permission window opens with **Restart Snaply** and **Reset Entry**; it closes by itself once a call succeeds again.

## Diagnostics

Off by default. With `diagnostics` on, Snaply appends one line per decision (drag started, zones shown, snapped where, a refused Accessibility call, shortcuts registered) to `~/Library/Logs/Snaply/snaply.log`: frames and zone numbers, never window titles, app names or text. The file is capped at 256 KB with one older copy kept. **Copy Diagnostics** in the menu puts a report on the clipboard: version, macOS version, displays, the layouts in use, access status and the last 200 log lines. Nothing is sent anywhere; pasting it into an issue is up to the user.

## When things go wrong

| Situation | What Snaply does |
|---|---|
| The target app is busy or hung | Accessibility calls give up after 0.5 s; the snap is skipped and can be repeated. Drag detection never calls the app. |
| An app or macOS moves the window again after the drop | Re-applied for up to 1 s. |
| The window will not take the size | Anchored to the zone, kept on screen. |
| `config.json` is invalid | The last good config stays active, the file is left alone, the error is shown. See [configuration](configuration.md#when-the-file-is-wrong). |
| A shortcut belongs to another app | The others are registered; the failed ones are listed in Settings. |
| Permission missing or revoked | Drag monitoring stops, the icon dims, the permission window explains the fix. Shortcuts open that window instead of failing silently. |
| A display is plugged or unplugged | Any drag in flight is cancelled; an open editor keeps its unsaved zones. |
| The overlay | Hidden on every mouse down, mouse up, trigger release and display change, so it cannot be left on screen. |

After setting a frame Snaply reads the real frame back and remembers that; nothing is assumed to have worked.
