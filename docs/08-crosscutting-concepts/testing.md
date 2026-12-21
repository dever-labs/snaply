# Concept: testing

## What is automated

`swift test` runs `SnaplyCoreTests` (45 tests), covering the logic that decides outcomes:

| Area | Examples |
|---|---|
| Zone placement | Flush tiling with no gap; uniform gap between zones and at edges; integral frames on odd-sized displays |
| Fixed-width zones | Whether locks apply on a display; locked zone keeps its points on different ultrawides; neighbours keep their proportions; fallback when it does not fit; survives save/load |
| Coordinate conversion | Flip round-trip |
| Hit testing | Zone under pointer; spanning near a border and inside the gap; smallest of overlapping zones; outside everything |
| Display selection | Largest overlap, nearest when off-screen |
| Next / previous | Cycling, wrapping, nearest when in no zone |
| Refused sizes | Too big, too small, bigger than the display |
| Editor | Snap thresholds, guides, splitting; linked edges resize both sides, stop at minimum size and at unattached zones, ignore unrelated dividers on the same line; drawn zones are clipped around existing ones; swapping two zones; no sticking to the drag's starting position |
| Config | Defaults when missing; round trip; partial files; invalid files reported and left untouched, and backed up before being replaced; the watcher noticing in-place edits, replaced files, deletion and re-creation; sanitizing of bad values; layout resolution per display; templates valid and covering the display |

CI runs these on every push and pull request, then builds the full app bundle.

## What is not automated

Everything in the `Snaply` target talks to live macOS services (Accessibility, the window server, event monitors, hot keys) and needs a granted permission, which a CI runner does not have. These are verified by hand.

## Manual test checklist

Run after changes to the app target, on a signed build with Accessibility granted.

**Permission**
- [ ] First launch shows the permission window; it closes by itself when access is granted.
- [ ] Revoking access dims the icon within a few seconds.

**Drag**
- [ ] ⇧ + drag a Finder window: zones appear on all displays; the one under the pointer is highlighted.
- [ ] Release over a zone: window fills it with the configured gap.
- [ ] Release on the border between two zones: window spans both.
- [ ] Release ⇧ before the mouse: nothing happens, overlay disappears.
- [ ] Press ⇧ only after starting the drag: zones appear.
- [ ] Drag a snapped window away without ⇧: it gets its old size back.
- [ ] ⇧ + drag-selecting text or resizing a window: no overlay.
- [ ] Repeat with Safari, a Chromium browser, an Electron app, Terminal, and a fixed-size window (System Settings).

**Shortcuts**
- [ ] ⌃⌥1…n move the focused window to each zone; ⌃⌥→/← cycle and wrap.
- [ ] A missing zone id and a full-screen window beep.
- [ ] Changing the modifiers in Settings takes effect immediately.

**Editor**
- [ ] Draw, move, resize, split, renumber, delete; edges stick to neighbours and fractions.
- [ ] Save applies immediately; Cancel and esc discard.

**Config**
- [ ] Edit `gap` in `config.json`: applied without restart.
- [ ] Break the JSON: warning in the menu, app keeps working, file unchanged.

**Multi-display**
- [ ] Each display keeps its own layout; unplug and re-plug keeps the assignment.
- [ ] Drag a window from one display into a zone on another with different resolution.
