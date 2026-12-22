# Configuration

Everything is in one file: `~/Library/Application Support/Snaply/config.json` (menu bar icon → **Reveal Config File**). The app writes it; you can edit it by hand, keep it in your dotfiles, or share layouts.

```json
{
  "version": 1,
  "enabled": true,
  "dragModifier": "shift",
  "requireModifier": true,
  "dropTargets": false,
  "hotkeysEnabled": true,
  "hotkeyModifiers": ["control", "option"],
  "gap": 8,
  "restoreSizeOnUnsnap": true,
  "showOverlayOnAllDisplays": true,
  "diagnostics": false,
  "layouts": [
    {
      "id": "my-layout",
      "name": "Code + Browser + Chat",
      "zones": [
        { "id": 1, "x": 0,   "y": 0,   "width": 0.5, "height": 1 },
        { "id": 2, "x": 0.5, "y": 0,   "width": 0.5, "height": 0.6 },
        { "id": 3, "x": 0.5, "y": 0.6, "width": 0.5, "height": 0.4 }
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
| `dropTargets` | bool, default `false` | `true`: a drag without the key shows a drop target in the middle of each zone, and only a drop on a target snaps. The key shows the full zones; `requireModifier` is not used |
| `hotkeysEnabled` | bool | Shortcuts on / off |
| `hotkeyModifiers` | array of modifiers | Sets the default shortcuts: combined with 1–9 (zones), ←/→ (previous / next zone) and ↑/↓ (previous / next display; registered only while two or more displays are connected). Must include control, option or command |
| `shortcuts` | array, default empty | Your own shortcuts, see below |
| `gap` | number, 0–64 | Points between zones and at the display edge |
| `restoreSizeOnUnsnap` | bool | Give a window its old size back when it is dragged out of a zone. A window leaving a zone at the right or bottom edge of the display gets the rest of its size when it is dropped, as far as it fits there |
| `showOverlayOnAllDisplays` | bool | Show zones on every display during a drag, or only the one under the pointer |
| `diagnostics` | bool, default `false` | Write what Snaply does to `~/Library/Logs/Snaply/snaply.log` (see [security and privacy](security-and-privacy.md)) |
| `layoutsPerDisplaySet` | bool, default `false` | Remember a display's layout per combination of connected displays; see [zones and displays](zones-and-displays.md#layouts-per-combination-of-displays-opt-in) |
| `displaySetLayouts` | object | Written by the app when the option is on: combination (display UUIDs, sorted, joined with `+`) → display UUID → layout id |
| `layouts[].id` | string | Unique; referenced by `displayLayouts` |
| `layouts[].allowOverlap` | bool, default `false` | Editor behaviour only: tiled with linked edges, or free to overlap |
| `layouts[].zones[].id` | integer ≥ 1 | The zone number |
| `layouts[].zones[].x` `y` `width` `height` | 0…1 | Fraction of the display's usable area, from the top-left |
| `layouts[].zones[].fixedWidth` | number (points), optional | Locked width; see [zones and displays](zones-and-displays.md#how-a-locked-width-is-applied) |
| `layouts[].zones[].fixedHeight` | number (points), optional | Locked height, the same for rows; see [zones and displays](zones-and-displays.md#locked-height) |
| `displayLayouts` | object | Display UUID → layout id. Machine-specific; layouts transfer between Macs, assignments do not |

## How the file is read

- **Every key is optional.** Missing keys take their default; `{"gap": 0}` is a valid file.
- **Odd values are repaired silently:** the gap is clamped; shortcut entries with an unknown action or unusable keys are dropped; zones are clamped into the display; empty or broken zones, duplicate zone numbers and duplicate layout ids are dropped (first wins); assignments to layouts that no longer exist are removed; an empty layout list is replaced by the defaults.
- **Edits are picked up as you save,** about a quarter of a second later. Snaply watches both the folder and the file, because editors save in two ways: some replace the file, others write into it.

## When the file is wrong

Invalid JSON or a value of the wrong type fails the whole load, and the error names the place (for example `layouts[0].zones[2].width`). Then:

- Snaply keeps running on the last good config.
- The file is left exactly as you wrote it; the menu and Settings show the error.
- If you change a setting in the app while the file is unreadable, the file is first copied to `config.invalid-<timestamp>.json` next to it, so hand-written layouts are not lost. If that copy cannot be made, nothing is overwritten.

## Your own shortcuts

Settings → **All shortcuts** → **Record** writes these; by hand they look like this:

```json
"shortcuts": [
  { "action": "zone:10", "keyCode": 29, "modifiers": ["control", "option"] },
  { "action": "layout:my-layout", "keyCode": 37, "modifiers": ["control", "option"] },
  { "action": "nextDisplay" }
]
```

| `action` | Does |
|---|---|
| `zone:N` | Focused window to zone N |
| `next`, `previous` | Next / previous zone |
| `nextDisplay`, `previousDisplay` | Focused window to the next / previous display (left to right, then top to bottom). A window sitting in a zone goes to the zone with the same number; any other keeps its size and relative place |
| `nextLayout` | Next layout on the display with the focused window. No default keys |
| `layout:ID` | That layout on the display with the focused window. No default keys |

- An entry replaces the default for its action. An entry without `keyCode` leaves the action with no shortcut.
- `keyCode` is the hardware key (a macOS virtual key code), so a shortcut stays on the same physical key in every keyboard layout. Settings names keys by their US-layout print.
- A shortcut needs control, option or command, unless it is a function key. Entries that do not are dropped.
- A key press never belongs to two actions. Recording keys that another action uses takes them from it, and Settings says which action lost them; that action then shows its default keys if they are free, otherwise none.
- In a hand-edited file, a default gives way to your own shortcut on the same keys, and of two of your own on the same keys the first one wins and Settings names the other.
