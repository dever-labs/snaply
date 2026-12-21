# Concept: displays and switching monitors

How Snaply behaves when you move between a home ultrawide, office monitors and the laptop panel.

## Three mechanisms

### 1. Every physical display remembers its own layout

`displayLayouts` maps a display's hardware UUID to a layout id. Plugging a known monitor back in restores its layout; nothing has to be switched by hand. The laptop panel is a display like any other and keeps its own.

### 2. A display Snaply has never seen gets a default by shape

| Display shape | Default layout |
|---|---|
| Width ≥ 2 × height (ultrawide, 21:9, 32:9) | *Ultrawide*: medium · large · two small stacked |
| Anything else (16:9, 16:10, laptop panels) | *2 Columns* |

Pick another layout from the menu once and that choice is remembered for that display. (`Config.layout(forDisplay:aspectRatio:)`.)

### 3. Layouts scale; locked zones do not

Zones are fractions of the display, so the same layout fits any resolution. For a zone that should have a *specific size* — the centre zone "as wide as a normal screen" on an ultrawide — select it in the editor and press **Lock Width**.

How a locked width is applied on a given display (`Geometry.resolvingFixedWidths`):

1. The vertical edges of all zones divide the display into columns.
2. Columns under a locked zone get its width in points.
3. The other columns keep their proportions to each other and share what is left.
4. If the locked zones together would need more than 80 % of the display's width, the lock is ignored on that display and the plain fractions are used.

Example — layout *medium 30 % · large 45 % locked at 1720 pt · small 25 %*:

| Display | Usable width | Centre zone | Left | Right |
|---|---|---|---|---|
| 3440 × 1440 ultrawide | 3440 pt | 1720 pt | 938 pt | 782 pt |
| 5120 × 1440 super-ultrawide | 5120 pt | 1720 pt | 1855 pt | 1545 pt |
| 1920 × 1080 | 1920 pt | 864 pt (45 %, lock ignored) | 576 pt | 480 pt |
| Laptop, 1512 pt | 1512 pt | 680 pt (45 %, lock ignored) | 454 pt | 378 pt |

So one layout can serve several monitors, and where it stops making sense (a three-column layout on a laptop) you simply assign that display a different layout — mechanism 1.

## What "points" means

macOS reports sizes in points, not physical pixels: a 5K display running at "looks like 2560 × 1440" is 2560 pt wide. Locked widths follow that, which is what you want — a window locked to 1720 pt shows the same amount of content everywhere.

## Not built: profiles per monitor combination

A *profile* would be a complete set of display → layout assignments selected by which monitors are connected (home, office, laptop only). It is deliberately not implemented yet, because per-display memory already gives each monitor its own arrangement automatically.

Profiles add something only when the **same display** should behave differently depending on what else is attached — typically the laptop panel: one full zone when it is a side screen at the desk, two columns when it is the only screen.

If that turns out to be needed, the natural design is:

```json
"profiles": [
  { "name": "Home", "displays": ["<ultrawide-uuid>", "<laptop-uuid>"],
    "displayLayouts": { "<ultrawide-uuid>": "ultrawide", "<laptop-uuid>": "full" } }
]
```

matched on the set of connected display UUIDs at every display-change notification, falling back to the global `displayLayouts`. It slots into `Config.layout(forDisplay:…)` without touching the snapping code.
