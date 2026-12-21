# Runtime: drag to snap

The central flow. One *gesture* is everything between a left mouse down and the matching mouse up.

## Sequence

```mermaid
sequenceDiagram
    actor User
    participant Mon as NSEvent monitor
    participant Drag as DragSnapController
    participant WS as WindowServer (CGWindowList)
    participant Eng as SnapEngine
    participant Ov as OverlayController
    participant AX as AXWindow (Accessibility)

    User->>Mon: mouse down
    Mon->>Drag: leftMouseDown
    Drag->>WS: windows containing the pointer
    WS-->>Drag: candidates with their bounds
    Drag->>Drag: new Gesture(downPoint, candidates)

    User->>Mon: drag
    Mon->>Drag: leftMouseDragged

    loop while dragging, at most once per frame (16 ms), until a move is seen
        Drag->>WS: current bounds
        Note over Drag: origin changed and size same = this window is moving<br/>size changed = it is being resized, drop it<br/>pointer moved 24 pt and nothing followed = not a window drag, stop
    end
    Drag-)Eng: windowLeftZone(...) queued: restore pre-snap size if it was snapped

    alt trigger key held
        Drag->>Eng: placedZones(on: each display) (once per gesture)
        Drag->>Ov: show(zones, highlighted under pointer)
    else trigger key released
        Drag->>Ov: hide()
    end

    User->>Mon: mouse up
    Mon->>Drag: leftMouseUp
    opt overlay visible and a zone is selected
        Drag->>WS: where is the window now?
        Drag->>AX: find(pid, matching bounds)
        Drag->>Eng: snap(window, to: union of selected zones, recheck: true)
        Eng->>AX: setFrame
        Eng-->>Eng: after 80, 300, 600, 1000 ms: still there? if not, set again
    end
    Drag->>Ov: hide()
    Drag->>Drag: gesture = nil
```

## Gesture state

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Armed: mouse down
    Armed --> Tracking: first drag event
    Armed --> Idle: mouse up
    Tracking --> Moving: a candidate's origin changed, size unchanged
    Tracking --> Ignored: pointer moved 24 pt, no window followed
    Ignored --> Idle: mouse up
    Tracking --> Idle: mouse up
    Moving --> ZonesShown: trigger key wanted
    ZonesShown --> Moving: trigger key no longer wanted
    ZonesShown --> Idle: mouse up, snap if a zone is selected
    Moving --> Idle: mouse up, no snap
```

"Trigger key wanted" means *held* in the default mode, and *not held* when **Show zones: on every drag** is selected.

## Design points

- **Zones appear on the first frame of the move.** The windows under the pointer are noted at mouse-down, so the first drag event can already see that one moved (1 pt is enough). The overlay windows are kept between drags, because creating a display-sized window is the slow part, and restoring a snapped window's old size is queued until after the zones are on screen.
- **Sampling is skipped when it cannot matter.** Every mouse press costs one window list query. After that, without the trigger key and with no remembered (snapped) window under the pointer, nothing more is asked.
- **Other drags are given up on quickly.** A dragged window follows the pointer point for point. Once the pointer has travelled 24 pt and no candidate has moved, the gesture is some other drag (selecting text, a slider, drawing) and sampling stops for the rest of it.
- **The trigger key can be pressed or released at any time during the drag.** Modifier changes arrive as `flagsChanged` events and run the same update.
- **Several candidates, not one.** All normal windows under the mouse-down point are tracked, so an invisible helper window on top of the real one does not defeat detection.
- **Resizes are ignored.** Dragging a window edge changes its size; such candidates are dropped.
- **Which zone is selected** is `Geometry.zones(at:in:spanThreshold:)`: the smallest zone under the pointer plus any zone within `max(gap/2 + 4, 12)` points, which is what makes dropping on a border span both neighbours.
- **The recheck after release** exists because some apps (custom title bars, Electron) position their window one final time when the button comes up, which would undo the snap.
- **macOS has its own tiling.** Since macOS 15, dragging a window to a screen edge (or the menu bar) makes the system tile it on release, and holding ⌥ while dragging shows the system's tiling preview. Snaply only observes events and cannot suppress that, so when a zone touches a screen edge both react to the same drop. Snaply re-applies its frame after the system animation (checks up to 1 s after release), but the system preview and the brief jump are visible. The clean fix is to switch the macOS drag triggers off, and Snaply asks once, after Accessibility is granted, whether to do that. It covers the three options under System Settings → Desktop & Dock: *Drag windows to screen edges to tile*, *Drag windows to menu bar to fill screen* and *Hold ⌥ key while dragging windows to tile*. While any of them is on, the menu and Settings show a warning with a **Turn Off** button. Keyboard tiling and the green window button are not affected.
- **Cancel paths:** release the trigger key before letting go, or drop outside every zone. A display change during a drag cancels the gesture.
