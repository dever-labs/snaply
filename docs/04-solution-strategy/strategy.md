# Solution strategy

Five ideas carry the design. Each one exists to serve a [quality goal](../01-introduction-and-goals/quality-goals.md).

## 1. Observe input, never intercept it

Mouse and modifier events come from an `NSEvent` **global monitor**, which hands Snaply a copy after the event has already been delivered. There is no event tap in the input path, so Snaply cannot add latency, cannot swallow a click, and there is no tap for macOS to disable when the app is slow.

Shortcuts use **Carbon hot keys**: the system delivers only the registered combinations, so Snaply never sees ordinary typing.

→ Goal 2, *never in the way*.

## 2. Detect "a window is moving" from the window server, not from the app

While the mouse is down, Snaply asks the window server (`CGWindowList`) where the windows under the pointer are, and compares with where they were at mouse-down. Origin changed and size unchanged means *moved*. This needs no call into the dragged app, so a busy or hung app cannot stall detection.

The Accessibility API is used only at two well-defined moments: when the mouse is released over a zone, and when a shortcut is pressed.

→ Goals 1 and 2.

## 3. Pure core, thin shell

All decisions — where a zone lands in pixels, which zone the pointer selects, what to do with a window that refuses its size, how to repair a config file — are pure functions in the `SnaplyCore` module with no AppKit dependency. They are covered by unit tests. The `Snaply` app target only translates between macOS and those functions.

→ Goals 1 and 4.

## 4. No long-lived derived state

Screens, layouts-per-display and zone frames are recomputed from `NSScreen` and the config whenever they are needed (once per gesture, once per shortcut). The only state kept across gestures is the pre-snap size of snapped windows. There is nothing to get out of sync when displays change, the Dock moves or the config is edited.

→ Goals 1 and 3.

## 5. Fail soft and say why

- Invalid `config.json`: keep the last good config, do not overwrite the file, show the parse error in the menu and Settings.
- Permission missing or revoked: stop the drag monitor, dim the icon, show a window that explains the fix including the stale-entry case.
- Shortcut taken by another app: the rest are still registered; Settings lists the ones that failed.
- A window that will not take the size (minimum size, fixed size): keep it anchored to the zone and on screen.

→ Goal 3.
