# Building blocks: SnaplyCore

Pure logic. Everything here is deterministic and unit tested.

## Models.swift

| Type | Responsibility |
|---|---|
| `Zone` | A snap target: integer `id` (≥ 1), a rectangle normalized to 0…1 of a display's usable area, origin top-left, and an optional `fixedWidth` in points. `sanitized()` clamps it into the unit square or rejects it. |
| `Layout` | A named set of zones with a string `id`. `nextFreeZoneID`, `zone(withID:)`, `sanitized()` (drops broken zones and duplicate ids). |
| `ModifierKey` | `shift`, `control`, `option`, `command` with symbols and canonical ordering. |
| `Config` | All settings plus `layouts` and `displayLayouts` (display UUID → layout id). Custom decoder makes **every key optional**. `sanitized()` repairs values. `layout(forDisplay:aspectRatio:)` resolves which layout a display uses. |

## Geometry.swift

| Function | What it answers |
|---|---|
| `Geometry.flipped(_:primaryHeight:)` | Convert between AppKit's bottom-left and the top-left global space. |
| `Geometry.frame(of:in:gap:)` | Where a zone lands in points on a display, with a uniform gap. Rounds edges so neighbours stay flush. |
| `Geometry.place(_:on:gap:)` | All zones of a layout on a display (`[PlacedZone]`), fixed widths applied. |
| `Geometry.resolvingFixedWidths(_:areaWidth:)` | Turns `Zone.fixedWidth` (points) into the fractions to use on a display of a given width, or leaves the layout alone if it would not fit. |
| `Geometry.zones(at:in:spanThreshold:)` | Which zones the pointer selects: the smallest zone under it, plus neighbours within the threshold (spanning). |
| `Geometry.union(_:)` | The rectangle covering several zones. |
| `Geometry.screen(for:in:)` / `screen(at:in:)` | Which display a window or point belongs to. |
| `Geometry.zone(matching:in:tolerance:)` | Which zone a window currently sits in. |
| `Geometry.neighbour(of:in:step:)` | Target for next / previous zone, wrapping. |
| `Geometry.origin(forActualSize:target:within:)` | Where to put a window that refused the requested size. |
| `EditorGeometry.guides / snap / split` | Edge snapping and splitting in the zone editor. |
| `EditorGeometry.movingEdge / overlaps / clipped / swappingPlaces` | Tiled editing: move a shared divider with every zone attached to it; keep drawn and moved zones off each other; trade two zones' places. |
| `Geometry.fixedWidthsApply(_:areaWidth:)` | Whether locked widths are in effect on a display of that width. |

`ScreenGeometry` (id, name, frame, visibleFrame) is the core's view of a display.

## Templates.swift

Ready-made layouts: *Full Screen*, N columns, N rows, grids, *Priority* (25/50/25), *Main + Stack*, *Top + Two Below*, *Ultrawide* (medium, large, two stacked small). `defaultLayouts()` seeds a new config; `all()` feeds the editor's template menu.

## ConfigStore.swift

`load()` returns one of three results:

| Result | Meaning | What the app does |
|---|---|---|
| `.missing(Config)` | No file yet | Uses defaults and writes them out |
| `.loaded(Config)` | Parsed and sanitized | Applies it |
| `.invalid(message)` | Not JSON, or a wrong type | Keeps the previous config, shows the message, **does not touch the file** |

`save(_:)` writes pretty-printed, key-sorted JSON atomically. `backUpCurrentFile()` copies the file aside before an unreadable one is replaced.

## ConfigWatcher.swift

Reports changes to the config file on disk, whether an editor replaced the file or wrote into it. Watches the folder and the file, debounces bursts, and renews the file watch after each change.
