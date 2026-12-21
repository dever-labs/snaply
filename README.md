# Snaply

Snap macOS windows into zones you define — by dragging with a key held, or with a shortcut per zone. Inspired by FancyZones in PowerToys.

- **Drag to snap:** hold ⇧ Shift while dragging a window, drop it on a zone. Drop on a border to span two zones.
- **Shortcut per zone:** every zone has a number. ⌃⌥1 … ⌃⌥9 sends the focused window there; ⌃⌥→ / ⌃⌥← cycle.
- **Your own zones:** a full-screen editor to draw, move, resize, split and number zones freely. Zones tile: drag a divider and the zones on both sides resize together. Overlapping zones are an opt-in per layout.
- **Per display:** each monitor remembers its layout. A zone can be locked to a width in points so it is the same size on every ultrawide.
- **Background agent:** lives in the menu bar, no Dock icon, optional launch at login.
- **Plain JSON config**, reloaded live. No network access, no dependencies, no private APIs.

## Install

```bash
brew install dever-labs/tap/snaply
```

Start Snaply from Applications and grant **Accessibility** access when asked (System Settings → Privacy & Security → Accessibility). macOS requires it for any app that moves other apps' windows; [what Snaply does with it](docs/08-crosscutting-concepts/security-and-privacy.md) is documented in full.

## Use

| Do this | To |
|---|---|
| ⇧ + drag a window | Show zones; release over one to snap |
| ⌃⌥1 … ⌃⌥9 | Move the focused window to zone 1 … 9 |
| ⌃⌥→ / ⌃⌥← | Next / previous zone |
| Menu bar icon → a layout | Switch layout for a display |
| Menu bar icon → Edit "…"… / New Layout… | Open the zone editor |
| Menu bar icon → Settings… | Trigger key, shortcut modifiers, gap, launch at login |

### Making your own zones

In the editor: drag on empty space to draw a zone, drag a zone to move it, drag its edges to resize. **Split** cuts the selected zone into halves, **1–9** renumbers it, **⌫** deletes it, **Lock Width** pins its width in points. Dragging an edge that zones share resizes all of them together; tick **Allow overlapping zones** if you want zones on top of or inside each other. Edges stick to other zones and to halves, thirds and quarters. Start from a template (Full Screen, columns, rows, grids, Ultrawide, …) or from nothing.

Config lives at `~/Library/Application Support/Snaply/config.json` — see [configuration](docs/08-crosscutting-concepts/configuration.md).

## Build from source

```bash
swift test
```

```bash
scripts/build-app.sh
```

```bash
open dist/Snaply.app
```

More in [local development](docs/07-deployment-view/local-development.md).

## Documentation

Architecture docs follow arc42 and live in [`docs/`](docs/README.md): goals, context, building blocks, runtime flows, deployment, security, decisions, risks.

## License

MIT
