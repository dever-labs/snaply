# Development

Needs macOS 13 or later and Xcode or the Swift toolchain (Swift 5.9+). There are no dependencies to install.

```bash
swift test
```

```bash
scripts/build-app.sh
```

```bash
open dist/Snaply.app
```

`build-app.sh` produces `dist/Snaply.app` and `dist/Snaply-<version>.zip`.

| Variable | Default | Meaning |
|---|---|---|
| `VERSION` | `0.0.0-dev` | App version |
| `ARCHS` | `arm64 x86_64` | `ARCHS=arm64` builds faster locally |
| `SIGN_IDENTITY` | `-` (ad-hoc) | Name or hash of a code signing identity |
| `BUILD_NUMBER` | `1` | `CFBundleVersion` |
| `SECURE_TIMESTAMP` | off | `1` adds Apple's secure timestamp (needed for notarization, needs network) |

```
Sources/SnaplyCore/     pure logic, unit tested
Sources/Snaply/         the app
Tests/SnaplyCoreTests/  unit tests
Resources/              Info.plist template, icon
scripts/                build-app.sh, generate-cask.sh, gh-app-token.py, make-icon.swift
.github/workflows/      ci, release-please, release
```

`swift run Snaply` works for a quick check, but without a bundle the Accessibility permission belongs to the terminal and launch at login is unavailable. Prefer the bundle.

## The Accessibility permission while developing

macOS ties the permission to the app's signature, and an ad-hoc signature is different for every build. After a rebuild the switch in System Settings still looks on, but access is refused. Two ways around it:

1. **Reset each time:** click *Reset Entry* in Snaply's permission window, then switch Snaply on again.
2. **Sign with a stable local certificate:** create a self-signed *Code Signing* certificate in Keychain Access (Certificate Assistant → Create a Certificate…), then build with `SIGN_IDENTITY="<its name>" scripts/build-app.sh`. The permission then survives rebuilds.

## Tests

`swift test` covers `SnaplyCore`: zone placement and gaps, locked widths, hit testing and spanning, display selection, next / previous, windows that refuse a size, the editor's tiling rules, and config loading, repair, backup and file watching. CI runs the tests and builds the app bundle on every push and pull request.

The app target is **not** covered: it talks to live macOS services and needs a granted permission, which a CI runner does not have. That is why decisions live in the core. Changes to the app target are checked by hand.

## Manual test checklist

On a build with Accessibility granted.

**Permission**
- [ ] First launch shows the permission window; it closes by itself when access is granted.
- [ ] Revoking access dims the icon within a few seconds.

**Drag**
- [ ] ⇧ + drag a Finder window: zones appear at once on all displays; the one under the pointer is highlighted.
- [ ] Release over a zone: the window fills it with the configured gap.
- [ ] Release on the border between two zones: the window spans both.
- [ ] Release ⇧ before the mouse: nothing happens, the overlay disappears.
- [ ] Press ⇧ only after starting the drag: zones appear.
- [ ] Drag a snapped window away without ⇧: it gets its old size back.
- [ ] ⇧ + drag-selecting text or resizing a window: no overlay.
- [ ] Repeat with Safari, a Chromium browser, an Electron app, Terminal and a fixed-size window (System Settings).

**Shortcuts**
- [ ] ⌃⌥1…n move the focused window to each zone; ⌃⌥→ / ← cycle and wrap.
- [ ] A shortcut right after a drag snap: the window stays in the second zone.
- [ ] A missing zone number and a full-screen window beep.
- [ ] Changing the modifiers in Settings takes effect immediately.

**Editor**
- [ ] Draw, move, swap, resize, split, renumber, delete; edges stick to neighbours and fractions.
- [ ] Save applies immediately; Cancel and esc discard.

**Config**
- [ ] Edit `gap` in `config.json`: applied without a restart.
- [ ] Break the JSON: warning in the menu, the app keeps working, the file is unchanged.

**Displays**
- [ ] Each display keeps its own layout; unplugging and re-plugging keeps the assignment.
- [ ] Drag a window from one display into a zone on another with a different resolution.

## Known gaps

| Gap | Possible direction |
|---|---|
| No automated tests for the app target | A scripted test app driven through the same engine |
| Shortcuts are one modifier set plus fixed keys; zones above 9 have none | A shortcut recorder and per-action bindings |
| No profiles per monitor combination | See [zones and displays](zones-and-displays.md#not-built-profiles-per-monitor-combination) |
| No locked height | Mirror the column logic for rows |
| No "move to the other display" action | A next-display action keeping the zone number |
| The editor has no undo and no numeric entry | `UndoManager`; inspector fields |
| No shortcut for switching layouts | Hot keys per layout |
| English only | String catalog |
| No diagnostic logging | Opt-in logging with a "copy diagnostics" item |
| Legacy shortcut API (Carbon) | Still what current tools rely on; isolated in `HotkeyManager` |
