# Snaply

> Snap macOS windows into zones you design yourself — drag with a key held, or press a shortcut per zone. FancyZones for the Mac.

[![CI](https://github.com/dever-labs/snaply/actions/workflows/ci.yml/badge.svg)](https://github.com/dever-labs/snaply/actions/workflows/ci.yml)
![Platform](https://img.shields.io/badge/platform-macOS%2013%2B-blue)
![License](https://img.shields.io/badge/license-MIT-green)
![Release](https://img.shields.io/github/v/release/dever-labs/snaply)

![An ultrawide display divided into four numbered zones, the centre one highlighted](docs/assets/zones.svg)

---

## What is Snaply?

Snaply is a small menu bar app that puts windows exactly where you want them. You define **zones** on each display; a window goes into a zone when you drop it there or press that zone's number.

It is built for people who know FancyZones from PowerToys on Windows and miss it on macOS — and who are tired of window tools that end up in a broken state. Snaply only watches input and never sits in its path, so it cannot slow down or swallow your mouse and keyboard, and it keeps working when an app or a config file misbehaves.

---

## Features

### Snap by dragging
- Hold **⇧ Shift** while dragging any window: your zones appear on every display
- Release over a zone and the window fills it
- Release on the border between zones to **span** them
- Let go of Shift before the mouse to cancel
- Drag a snapped window away and it gets its previous size back
- Rather not hold a key? Turn on **drop targets** in Settings: every window drag then shows a target in the middle of each zone, and dropping the window on one snaps it there. Dropped anywhere else, the window just moves

### Snap from the keyboard
- Every zone has a **number**
- **⌃⌥1 … ⌃⌥9** sends the focused window to that zone
- **⌃⌥→ / ⌃⌥←** moves it to the next / previous zone
- **⌃⌥↓ / ⌃⌥↑** sends it to the next / previous display, into the zone with the same number (with two or more displays connected)
- **Record your own shortcut** for anything: a zone above 9, switching to a layout, the next layout, or other keys for the defaults. Keys can only belong to one action: recording keys already in use moves them

### Zones the way you want them
- Full-screen editor on the display itself: **draw, move, resize, split, renumber, delete**
- Zones **tile**: drag a divider and the zones on both sides resize together
- Edges stick to other zones and to halves, thirds and quarters
- **Type exact numbers** for a zone's position and size in points, and **undo** any step with ⌘Z
- Start from a template — Full Screen, columns, rows, grids, Main + Stack, Ultrawide — or from nothing
- Overlapping or nested zones are available as a per-layout option

### Made for more than one monitor
- Each physical display **remembers its own layout**, also after unplugging
- A display Snaply has not seen before gets a sensible default for its shape
- Optionally, a display remembers a layout **per combination of connected displays**: the laptop panel one way beside your desk monitor, another way on its own
- **Lock Width** keeps a zone at a fixed width in points, so your main zone is the same size on every ultrawide; on a smaller screen the layout falls back to its proportions. **Lock Height** does the same for rows

### Stays out of the way
- Menu bar only: no Dock icon, no main window, optional launch at login
- One readable **JSON config**, reloaded live when you edit it
- **No network access, no telemetry, no third-party dependencies, no private APIs**

---

## Install

```bash
brew install dever-labs/tap/snaply
```

Homebrew 7 and later only loads casks from taps you have trusted. If the install is refused with "untrusted tap", trust this cask and run the install again:

```bash
brew trust --cask dever-labs/tap/snaply
```

Requires macOS 13 (Ventura) or later, Apple silicon or Intel.

### First launch

1. Open **Snaply** from Applications. Its icon appears in the menu bar.
2. Grant **Accessibility** access when asked: *System Settings → Privacy & Security → Accessibility → Snaply*. The window closes by itself once access is granted.
3. Optional: menu bar icon → **Settings…** → **Launch at login**.

macOS requires Accessibility access for any app that moves another app's windows. See [Privacy](#privacy) for exactly what Snaply does with it.

---

## Using Snaply

| Do this | To |
|---|---|
| ⇧ + drag a window | Show zones; release over one to snap |
| ⌃⌥1 … ⌃⌥9 | Move the focused window to zone 1 … 9 |
| ⌃⌥→ / ⌃⌥← | Next / previous zone |
| ⌃⌥↓ / ⌃⌥↑ | Next / previous display, when more than one is connected |
| Settings → **All shortcuts** → **Record** | Give any action its own keys, or none |
| Menu bar icon → **Snap Focused Window** | The same actions from the menu, with their current keys |
| Menu bar icon → a layout name, or **Next Layout** | Switch the layout of a display; its zones flash briefly |
| Menu bar icon → **Edit "…"…** or **New Layout…** | Open the zone editor |
| Menu bar icon → **Settings…** | Trigger key, drop targets, shortcuts, gap, layouts per display combination, diagnostic log, launch at login |
| Menu bar icon → **Copy Diagnostics** | Put a report for an issue on the clipboard |

The trigger key and the shortcut modifiers can be changed in Settings.

### Designing your own zones

Open the editor from the menu bar icon. It covers the display, so you edit zones at their real size.

| In the editor | Does |
|---|---|
| Drag on empty space | Draws a new zone |
| Drag a zone onto another | Swaps the two |
| Drag a zone into free space | Moves it |
| Drag an edge or corner | Resizes it — and every zone sharing that edge |
| **Split ◫** / **Split ⊟** | Cuts the selected zone into left/right or top/bottom halves |
| **1 – 9** | Renumbers the selected zone (swaps if the number is taken) |
| **Lock Width** / **Lock Height** | Pins the selected zone's width / height in points |
| **X Y W H** fields | Type the selected zone's position and size in points; Tab or Return applies |
| **⌘Z** / **⇧⌘Z** | Undo / redo, back to how the layout was when the editor opened |
| **⌫** | Deletes the selected zone |
| **Start from Template** | Replaces the zones with a ready-made layout |
| **⏎** or **⌘S** / **esc** | Save / cancel |

A few layouts and how to get them:

- **Two halves:** *Full Screen* → select the zone → *Split ◫* (side by side) or *Split ⊟* (stacked)
- **Large left, two stacked right:** *Full Screen* → *Split ◫* → select the right half → *Split ⊟* → drag the dividers
- **Medium · large · two small (ultrawide):** template *Ultrawide*, adjust the dividers, select the centre zone and *Lock Width*

More in [zones and displays](docs/zones-and-displays.md), including what happens when you switch monitors.

---

## Configuration

Everything is stored in `~/Library/Application Support/Snaply/config.json` (menu bar icon → **Reveal Config File**). Edits are picked up as soon as you save. A file with a mistake in it is reported and left alone; if you then change a setting in the app, the unreadable file is first kept as `config.invalid-….json` next to it.

```json
{
  "dragModifier": "shift",
  "hotkeyModifiers": ["control", "option"],
  "gap": 8,
  "layouts": [
    {
      "id": "desk",
      "name": "Desk",
      "zones": [
        { "id": 1, "x": 0,    "y": 0,   "width": 0.3,  "height": 1 },
        { "id": 2, "x": 0.3,  "y": 0,   "width": 0.45, "height": 1, "fixedWidth": 1720 },
        { "id": 3, "x": 0.75, "y": 0,   "width": 0.25, "height": 0.5 },
        { "id": 4, "x": 0.75, "y": 0.5, "width": 0.25, "height": 0.5 }
      ]
    }
  ]
}
```

Zone coordinates are fractions of the display's usable area, measured from the top-left. Every key is optional. Full reference: [configuration](docs/configuration.md).

---

## Troubleshooting

**Snaply is switched on under Accessibility but still asks for access.**
macOS ties the permission to one exact build of an app, and can keep a stale entry after an update. Click **Reset Entry** in Snaply's permission window, then switch Snaply on again.

**Snapping stopped working and a window says access stopped working.**
macOS still lists Snaply as allowed but refuses its requests, which happens when the app was updated or replaced while it was running. Click **Restart Snaply**; if the window comes back, click **Reset Entry** and switch Snaply on again.

**The window jumps to a half or quarter of the screen before settling in the zone.**
That is macOS' own tiling reacting to the same drag — at a screen edge, at the menu bar, or whenever ⌥ is held. Snaply asks once whether to switch it off; if you kept it, open Snaply's Settings and choose **Turn Off** under *macOS Window Tiling*, or switch off the three drag options under *Tiled windows* in System Settings → Desktop & Dock.

**A shortcut does nothing.**
Another app may own that key combination — Settings lists the ones Snaply could not register. If you recorded those keys for another action, they moved to it: Settings → **All shortcuts** shows what each action has now. ⌃⌥↓ / ⌃⌥↑ are only active with two or more displays. A beep means there is no zone with that number on the window's display, or the window is in full screen.

**Something else does not snap and you want to know why.**
Turn on **Keep a diagnostic log** in Settings, repeat what failed, then choose **Copy Diagnostics** from the menu bar icon and paste it into an issue. It holds Snaply's version, your displays and zones, and what Snaply decided — no window titles, app names or text.

**A window does not fill its zone exactly.**
Some windows have a minimum or fixed size. Snaply keeps them anchored to the zone and on screen rather than forcing them.

---

## Privacy

Accessibility access is powerful, so this is spelled out:

- Snaply reads **position, size, role and full-screen state** of windows, and sets position and size. Nothing else: no window titles, no text, no screen content.
- It **does not see what you type.** Shortcuts are registered with the system, which delivers only those combinations. While dragging it observes mouse buttons and modifier keys only.
- It **cannot delay, block or change** your input.
- It makes **no network connections.** It writes its config file, one preference flag of its own and, only if you switch it on, a diagnostic log on your Mac, and nothing else — with one exception you choose yourself: if you accept its offer to turn off macOS' drag tiling, it switches off those three macOS settings.

The full account, including the list of system interfaces used, is in [security and privacy](docs/security-and-privacy.md).

---

## Build from source

Needs macOS 13+ and Xcode or the Swift toolchain (Swift 5.9 or later).

```bash
swift test
```

```bash
scripts/build-app.sh
```

```bash
open dist/Snaply.app
```

See [development](docs/development.md) for signing options and why a locally rebuilt app needs its Accessibility permission granted again.

---

## Documentation

How Snaply is built and why, in [`docs/`](docs/README.md):

| | |
|---|---|
| [How it works](docs/how-it-works.md) | [Security and privacy](docs/security-and-privacy.md) |
| [Zones and displays](docs/zones-and-displays.md) | [Development](docs/development.md) |
| [Configuration](docs/configuration.md) | [Releasing](docs/releasing.md) |

---

## Contributing

Issues and pull requests are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md) for the workflow, where code belongs and the commit format. Everyone taking part is expected to follow the [Code of Conduct](CODE_OF_CONDUCT.md).

Found a security problem? Please report it privately as described in [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE)
