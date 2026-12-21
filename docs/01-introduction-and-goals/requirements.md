# Requirements overview

Snaply is a macOS menu bar utility that arranges windows into user-defined **zones**, in the spirit of FancyZones from PowerToys on Windows.

## Core features

| # | Feature | How it shows up |
|---|---|---|
| F1 | **Drag to snap** | Hold the trigger key (default ⇧ Shift) while dragging a window. The zones of every display appear; releasing the mouse over a zone moves and resizes the window into it. |
| F2 | **Span zones** | Dropping near the border between zones fills all of them (the bounding rectangle). |
| F3 | **Snap by shortcut** | Every zone has a numeric **id**. ⌃⌥1 … ⌃⌥9 sends the focused window to that zone on the display it is on. ⌃⌥→ / ⌃⌥← move to the next / previous zone. |
| F4 | **Custom layouts** | A full-screen editor on the target display: draw, move, resize, split, renumber and delete zones. Zones tile by default (shared edges move together); overlap is an option per layout. Ready-made templates as a starting point. |
| F5 | **Per-display layouts** | Each physical display remembers its own layout, across restarts and re-plugging. |
| F5b | **Fixed-width zones** | A zone can be locked to a width in points, so e.g. the centre zone is the same size on every ultrawide; neighbours share the rest. Falls back to proportions where it does not fit. |
| F6 | **Background agent** | No Dock icon, no main window. Lives in the menu bar, can launch at login. |
| F7 | **Restore size** | Dragging a window out of a zone gives it back the size it had before snapping (optional). |
| F8 | **Plain-text config** | Everything is in one JSON file that can be edited by hand and is reloaded live. |

## Explicit non-goals

- Not a tiling window manager: windows are only moved when the user asks.
- No window animation, no window borders, no workspace management.
- No per-app rules or automatic placement of new windows.
- No telemetry, accounts, network access or auto-update (updates come through Homebrew).

## Defaults

| Setting | Default |
|---|---|
| Trigger key for drag | ⇧ Shift |
| Shortcut modifiers | ⌃⌥ (Control + Option) |
| Gap between zones | 8 pt |
| Layout on a new display | *2 Columns*; *Ultrawide* (medium, large, two stacked small) when the display is at least 2:1 wide |
