# Concept: coordinates and geometry

## Three spaces

| Space | Origin | Used by | In code |
|---|---|---|---|
| **AppKit** | Bottom-left of the primary display, y up | `NSScreen.frame`, `NSEvent.mouseLocation`, `NSWindow.setFrame` | Only inside `Platform.swift`, `Overlay.swift`, `ZoneEditor.swift` when creating windows |
| **Global top-left** | Top-left of the primary display, y down | Accessibility, `CGWindowList` | **All** logic in `SnaplyCore`, `SnapEngine`, `DragSnapController` |
| **Normalized** | Top-left of a display's usable area, 0…1 | `Zone` in the config | `Zone`, `EditorGeometry` |

Conversion AppKit ↔ global is one subtraction: `y' = primaryHeight − maxY` (`Geometry.flipped`). It happens once, in `Screens.all()` and `Screens.pointer`.

## From a zone to pixels

```
visibleFrame   = display minus menu bar and Dock (global top-left space)
area           = visibleFrame inset by gap/2
raw            = area.origin + zone.rect × area.size
frame          = raw inset by gap/2, edges rounded to whole points
```

The result: exactly `gap` points between neighbouring zones **and** between a zone and the display edge. Rounding the four edges (not origin and size) keeps adjacent zones flush on displays whose size does not divide evenly.

Because zones are normalized against the *visible* frame, a layout adapts by itself when the Dock is moved, shown or hidden, or when the resolution changes.

## Selecting zones under the pointer

`Geometry.zones(at:in:spanThreshold:)`:

1. Among zones containing the point, take the one with the smallest area (the *primary*). This makes nested zones reachable.
2. Add every other zone whose frame, grown by the threshold, contains the point and that does not itself contain it.
3. The window is snapped to the bounding rectangle of the result.

In the gap between two zones no zone contains the pointer, so step 2 picks up both neighbours: dropping on a border spans.

## Identifying displays

`Screens.identifier(of:)` uses `CGDisplayCreateUUIDFromDisplayID`, which is stable for a physical display across restarts and re-plugging. That UUID is the key in `displayLayouts`. A display with no entry gets a default chosen from its aspect ratio.

## Which display a window belongs to

The display that contains the largest part of the window; if it is entirely off every display, the nearest one (`Geometry.screen(for:in:)`).
