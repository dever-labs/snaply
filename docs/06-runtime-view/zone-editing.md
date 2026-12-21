# Runtime: creating and editing zones

Zones are entirely user-defined. Templates are only a starting point.

## Opening the editor

Menu bar icon → (display name, if more than one display) → **Edit "‹layout›"…** or **New Layout…**. *New Layout* starts from a copy of the current zones under a new id.

The editor is a borderless window covering that display, so zones are drawn at their real size and position. A small floating panel holds the name, tools and Save / Cancel.

## What the user can do

| Action | How |
|---|---|
| Draw a zone | Drag on empty space |
| Swap two zones | Drag one onto the other; they trade places and keep their numbers |
| Move a zone | Drag it into free space |
| Resize a zone | Drag an edge or corner (10 pt grip). Zones sharing that edge resize with it |
| Let zones overlap | Tick **Allow overlapping zones** |
| Split a zone in two | Select it, **Split ◫** (left/right) or **Split ⊟** (top/bottom) |
| Keep a zone's width in points | Select it, **Lock Width**. Click again to unlock. See [displays and switching monitors](../08-crosscutting-concepts/displays-and-monitor-switching.md) |
| Change a zone's number | Select it, press 1–9. If the number is taken, the two zones swap ids |
| Delete a zone | Select it, ⌫ or **Delete** |
| Start over | **Clear**, or pick a template from **Start from Template** |
| Save | ⏎, ⌘S or **Save** |
| Cancel | esc or **Cancel** |

Zones do not have to cover the whole display.

## Tiling (the default)

A layout is treated as tiles that sit side by side:

- **Dragging an edge moves the whole divider.** Every zone attached to that stretch of the edge follows: zones on the same side grow or shrink alike, zones across it do the opposite. Nothing overlaps and no hole opens. Dragging the divider between a left zone and two stacked zones on the right resizes all three.
- Only zones actually touching the dragged stretch are affected; an unrelated divider that happens to sit on the same line elsewhere stays put.
- The drag stops where any affected zone would become smaller than 4 % of the display.
- An edge with nothing attached (next to empty space) moves alone and stops at the next zone.
- **Drawing** a new zone is clipped around existing ones. **Dragging a zone onto another** highlights it and swaps the two on release; dragging into free space moves it.
- An edge does not stick to the position it started from, so small adjustments are smooth; snapping to other guides starts 10 pt away.

Implemented by `EditorGeometry.movingEdge`, `clipped`, `overlaps`, `swappingPlaces` and `snap(…startingAt:)`.

## Locked widths while editing

On a display wide enough for the locks, resizing a locked zone updates its locked width. On a display where the locks are not in effect (the zones are shown by proportion there, and the caption says so), resizing changes only the proportions and leaves the locked width alone.

## If the display changes while editing

Work in progress is never dropped silently. If the display is still there (resolution or arrangement changed, Dock moved) the editor reopens on it with the zones as they were. If the display was disconnected and there are unsaved changes, Snaply asks whether to save them.

## Overlapping zones (opt-in)

Tick **Allow overlapping zones** in the editor panel (stored per layout as `allowOverlap`). Edges then move independently and zones may be placed on top of or inside each other — useful for, say, a centred "focus" zone over a normal tiling. When snapping, the smallest zone under the pointer wins, so a small zone inside a large one stays reachable.

Examples that are a few clicks each:

- **One full zone:** template *Full Screen*.
- **Two halves side by side or stacked:** *Full Screen* → select → *Split ◫* or *Split ⊟*.
- **Medium, large, two small stacked (ultrawide):** template *Ultrawide*, drag the dividers to taste, select the centre zone and *Lock Width* so it stays that wide on other ultrawides.
- **Three unequal columns:** *3 Columns*, then drag the inner edges.
- **Large left, two stacked right:** *Full Screen* → *Split ◫* → select the right half → *Split ⊟* → drag the divider.

## Edge snapping

While drawing, moving or resizing, edges stick (within 10 pt) to:

- the display edges,
- ¼, ⅓, ½, ⅔, ¾ of the display,
- the edges of every other zone.

This is `EditorGeometry.guides` + `EditorGeometry.snap`, and it is what makes it easy to build gap-free tilings by hand.

## Saving

```mermaid
sequenceDiagram
    participant Ed as ZoneEditor
    participant App as AppDelegate
    participant Store as ConfigStore

    Ed->>Ed: Layout(id, name, zones).sanitized()
    Ed->>App: onFinish(layout)
    App->>App: replace layout with same id, or append
    App->>App: displayLayouts[this display] = layout.id
    App->>App: apply(config, persist: true)
    App->>Store: save(config)
```

Saving with zero zones is refused (beep). The saved layout is immediately active on that display and selectable on every other display from the menu.

## By hand

The same data can be written directly in `config.json`; see [configuration](../08-crosscutting-concepts/configuration.md). The file is reloaded on save.
