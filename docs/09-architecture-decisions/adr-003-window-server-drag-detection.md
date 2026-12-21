# ADR-003: Detect window moves from the window server

## Context

A mouse drag is not necessarily a window drag: it can be text selection, a slider, a resize, a drag inside a canvas. Snaply must show zones only when a window is actually moving. Options:

1. **Ask Accessibility what is under the pointer** at mouse-down and guess from its role (title bar, toolbar…). Breaks on apps with custom title bars, and every query is IPC into the app.
2. **Poll the window's AX position** during the drag. Correct, but each poll blocks on the dragged app, which is busy handling the drag.
3. **Ask the window server** (`CGWindowListCopyWindowInfo`) for window bounds and compare over time. Independent of the app, needs no permission, cheap.

## Decision

Option 3. At the first drag event, record every normal window under the mouse-down point with its bounds. Sample (at most every 40 ms, and only while the answer matters) until one has a changed origin and unchanged size: that window is moving. Use Accessibility only at mouse-up, to set the frame.

To map the window server's window to an AX element without the private `_AXUIElementGetWindow`, match by owner pid and frame, falling back to the app's focused window.

## Consequences

- Works with any app, including custom-drawn title bars, because it looks at the effect, not the cause.
- A hung app cannot stall the drag path.
- Resizes are distinguished from moves for free (size changes).
- No private API.
- Matching by frame could pick the wrong window if an app has two windows with identical frames; the focused-window fallback and the fact that the dragged window is frontmost make this unlikely, and the result would be snapping its twin.
- One window list query per drag gesture, plus samples only when the trigger is held or a snapped window is under the pointer.
