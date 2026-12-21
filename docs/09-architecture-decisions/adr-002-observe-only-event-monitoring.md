# ADR-002: Observe input with NSEvent monitors instead of an event tap

## Context

To know that a window is being dragged with a modifier held, Snaply must see mouse and modifier events of other apps. macOS offers two mechanisms:

- **`CGEventTap`**: sits in the event stream. Can modify or drop events. If its callback is slow, the whole system's input lags and macOS disables the tap; apps then silently stop working until they re-enable it. A frequent source of "the tool stopped responding" bugs.
- **`NSEvent.addGlobalMonitorForEvents`**: delivers copies of events on the main run loop after they were dispatched. Cannot modify anything.

Snaply never needs to change or block an event.

## Decision

Use `NSEvent` global monitors (plus a local monitor for Snaply's own windows) for `leftMouseDown`, `leftMouseDragged`, `leftMouseUp` and `flagsChanged`.

## Consequences

- Snaply cannot cause input lag or lose clicks, whatever it does in its handler.
- There is no tap to be disabled and re-enabled; one class of stuck states does not exist.
- Snaply cannot suppress the system's own behaviour for a modifier-drag. The default trigger (Shift) has none; Option, which macOS uses for its own tiling preview, is selectable but may overlap.
- Events are delivered slightly after the fact. Irrelevant here: the overlay follows the pointer, it does not steer it.
- Monitors registered before Accessibility is granted do not receive events, so they are installed only once trust is confirmed and reinstalled if it changes.
