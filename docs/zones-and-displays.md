# Zones and displays

## Zones and layouts

A **zone** is a rectangle with a number. A **layout** is a named set of zones. Zones are entirely yours to define: they need not cover the display, and the number is both what the overlay shows and what the shortcut addresses (1–9 have default shortcuts; a higher number is reached by dragging, from the menu, or with a shortcut you record).

Templates — Full Screen, columns, rows, grids, Priority, Main + Stack, Ultrawide — are only starting points.

## The editor

Menu bar icon → **Edit "…"…** or **New Layout…**. The editor covers the display, so zones are edited at their real size. The README lists [every action](../README.md#designing-your-own-zones).

### Tiling (the default)

A layout is treated as tiles sitting side by side:

- **Dragging an edge moves the whole divider.** Every zone attached to that stretch of the edge follows: zones on one side grow, zones across it shrink. Nothing overlaps and no hole opens. Only zones actually touching the dragged stretch are affected.
- The drag stops where a zone would become smaller than 4 % of the display.
- A newly drawn zone is clipped around existing ones.
- Dragging a zone onto another swaps the two (each keeps its number); dragging into free space moves it.
- Edges stick, within 10 pt, to the display edges, to ¼ ⅓ ½ ⅔ ¾, and to the edges of other zones — but not to where the drag started, so small adjustments stay smooth.

### Exact numbers and undo

The panel shows the selected zone's **X, Y, W and H** in points of the display being edited. Typing a number and pressing Tab or Return applies it under the same rules as a drag: in a tiled layout the neighbours sharing that edge follow, and a value that would squeeze a zone below the minimum is limited. The numbers are a way to place an edge precisely on this display; what is stored is still the fraction.

Every step — drawing, moving, resizing, splitting, renumbering, deleting, locking, a typed number, a template — can be undone with **⌘Z** and redone with **⇧⌘Z**, up to 100 steps. A drag is one step. The history lasts as long as the editor is open.

### Overlapping zones (opt-in)

**Allow overlapping zones** (stored per layout as `allowOverlap`) makes edges move independently and lets zones sit on or inside each other — for example a centred "focus" zone over a normal tiling. When snapping, the smallest zone under the pointer wins, so a zone inside another stays reachable.

### If the display changes while editing

Unsaved zones are never dropped silently. If the display is still there, the editor reopens on it with your work; if it was disconnected, Snaply asks whether to save.

## Switching monitors

Three mechanisms, and one [option](#layouts-per-combination-of-displays-opt-in), cover moving between, say, a home ultrawide, office monitors and the laptop panel.

**1. Every physical display remembers its own layout.** Assignments are keyed by the display's hardware UUID, which is stable across restarts and re-plugging. Plug a known monitor back in and its layout is there.

**2. A display Snaply has not seen gets a default by shape.**

| Display | Default |
|---|---|
| Width ≥ 2 × height (21:9, 32:9) | *Ultrawide*: medium · large · two small stacked |
| Anything else (16:9, 16:10, laptop panels) | *2 Columns* |

Pick another layout from the menu once, and that display remembers it.

**3. Layouts scale; locked zones do not.** Fractions fit any resolution. For a zone that should have a *specific* width — the centre zone "as wide as a normal screen" on an ultrawide — select it in the editor and press **Lock Width**. **Lock Height** does the same for rows.

### How a locked width is applied

1. The vertical edges of all zones divide the display into columns.
2. Columns under a locked zone get its width in points.
3. The other columns keep their proportions and share the rest.
4. If the locked zones would need more than 80 % of the display's width, the lock is ignored on that display and the plain fractions are used.

Example — *medium 30 % · large 45 % locked at 1720 pt · small 25 %*:

| Display | Centre | Left | Right |
|---|---|---|---|
| 3440 pt ultrawide | 1720 pt | 938 pt | 782 pt |
| 5120 pt super-ultrawide | 1720 pt | 1855 pt | 1545 pt |
| 1920 pt | 864 pt (lock ignored) | 576 pt | 480 pt |
| 1512 pt laptop | 680 pt (lock ignored) | 454 pt | 378 pt |

Widths are in points, not physical pixels: a 5K display running at "looks like 2560 × 1440" is 2560 pt wide. A window locked to 1720 pt therefore shows the same amount of content everywhere.

Editing a locked zone on a display where the lock is not in effect changes only the proportions and leaves the locked width alone; the zone's caption says so.

### Locked height

**Lock Height** does the same for rows, with `fixedHeight`: the zone keeps its height in points on every display that is tall enough, and the zones above and below share the rest. It is worked out exactly like a locked width, with rows in place of columns, and independently of it: on a display that is wide enough but too short, the width lock holds while the height falls back to its proportion.

### Layouts per combination of displays (opt-in)

Per-display memory cannot make the *same* display behave differently depending on what else is connected — typically the laptop panel: one full zone as a side screen at the desk, two columns when it is the only screen.

**Remember layouts per combination of displays** in Settings (`layoutsPerDisplaySet`) adds that. With it on, choosing a layout for a display is remembered for exactly the displays connected at that moment. Looking a layout up goes:

1. the choice made for this display in this combination (`displaySetLayouts`),
2. else the display's general choice (`displayLayouts`),
3. else the default by shape.

The general choice is the first layout ever chosen for a display; later choices made with the option on do not overwrite it, so a combination you never chose for keeps behaving as before. There are no named profiles to manage: the combination of displays is the profile.

It is off by default because closing the laptop lid is also a change of combination, and most people expect a monitor to keep its layout through that.

## Moving a window between displays

**Next Display** and **Previous Display** (⌃⌥↓ / ⌃⌥↑, and in the menu) send the focused window to the neighbouring display. Displays are ordered left to right, then top to bottom, and the order wraps around.

- A window sitting in a zone goes to the zone with the same number on the other display.
- Any other window, or one whose zone number does not exist there, keeps its size and its place relative to the display; it is only made smaller where it would not fit.
- With a single display the two default shortcuts are not registered, so the keys stay free for other apps, and the menu items are hidden. They come back when a display is connected.

There is no action for moving a window to another *desktop* (Space): macOS offers no supported way to do that to another app's window. See [known gaps](development.md#known-gaps).
