# Concept: configuration

**Location:** `~/Library/Application Support/Snaply/config.json` (menu → *Reveal Config File*).

## Schema

```json
{
  "version": 1,
  "enabled": true,
  "dragModifier": "shift",
  "requireModifier": true,
  "hotkeysEnabled": true,
  "hotkeyModifiers": ["control", "option"],
  "gap": 8,
  "restoreSizeOnUnsnap": true,
  "showOverlayOnAllDisplays": true,
  "layouts": [
    {
      "id": "my-layout",
      "name": "Code + Browser + Chat",
      "zones": [
        { "id": 1, "x": 0,    "y": 0,   "width": 0.5,  "height": 1 },
        { "id": 2, "x": 0.5,  "y": 0,   "width": 0.5,  "height": 0.6 },
        { "id": 3, "x": 0.5,  "y": 0.6, "width": 0.5,  "height": 0.4 }
      ]
    }
  ],
  "displayLayouts": {
    "37D8832A-2D66-02CA-B9F7-8F30A301B230": "my-layout"
  }
}
```

| Key | Type | Meaning |
|---|---|---|
| `enabled` | bool | Master switch for drag snapping and shortcuts |
| `dragModifier` | `shift` \| `control` \| `option` \| `command` | Trigger key while dragging |
| `requireModifier` | bool | `true`: zones show while the key is held. `false`: zones show on every drag and the key hides them |
| `hotkeysEnabled` | bool | Global shortcuts on/off |
| `hotkeyModifiers` | array of modifiers | Combined with 1–9 and ←/→. Must include control, option or command |
| `gap` | number, 0–64 | Points between zones and at the display edge |
| `restoreSizeOnUnsnap` | bool | Give a window its old size back when dragged out of a zone |
| `showOverlayOnAllDisplays` | bool | Show zones on every display during a drag, or only the one under the pointer |
| `layouts[].id` | string | Unique; referenced by `displayLayouts` |
| `layouts[].allowOverlap` | bool, default `false` | Editor behaviour: `false` keeps zones tiled with linked edges, `true` lets them overlap. Does not affect snapping; hand-written overlapping zones work either way |
| `layouts[].zones[].id` | integer ≥ 1 | The zone number: shown in the overlay, used by shortcuts (1–9) |
| `layouts[].zones[].x/y/width/height` | 0…1 | Fraction of the display's usable area, origin top-left |
| `layouts[].zones[].fixedWidth` | number (points), optional | Keep this width on displays that are wide enough; neighbours share the rest. Ignored where the locked zones would need more than 80 % of the display |
| `displayLayouts` | object | Display UUID → layout id |

## Rules the loader enforces

- **Every key is optional.** Missing keys take their default, so a file can be as small as `{"gap": 0}`.
- **Wrong types fail the whole load** (and are reported with the path, e.g. `layouts[0].zones[2].width`). Snaply keeps running on the previous config and does not overwrite the file.
- **Repairs done silently** by `sanitized()`: gap clamped to 0–64; zones clamped into the display; `fixedWidth` outside 50–20000 removed; zones that are empty, non-finite or have an id below 1 dropped; duplicate zone ids and duplicate layout ids dropped (first wins); assignments to layouts that no longer exist removed; an empty layout list replaced with the defaults.
- **Written by the app** as pretty-printed JSON with sorted keys, atomically.

## Ownership

`AppDelegate` holds the one authoritative `Config` value. Components get copies. See [config reload](../06-runtime-view/config-reload.md).
