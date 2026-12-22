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
Sources/SnaplyMain/     the executable: one line that starts the app
Sources/SnaplyTestWindow/  a plain window for the end-to-end tests
Tests/SnaplyCoreTests/  unit tests
Tests/SnaplyAppTests/   end-to-end tests against real windows
Resources/              Info.plist template, icon
scripts/                build-app.sh, e2e.sh, generate-cask.sh, gh-app-token.py, make-icon.swift
.github/workflows/      ci, macos-compat, release-please, release
```

`swift run Snaply` works for a quick check, but without a bundle the Accessibility permission belongs to the terminal and launch at login is unavailable. Prefer the bundle.

## The Accessibility permission while developing

macOS ties the permission to the app's signature, and an ad-hoc signature is different for every build. After a rebuild the switch in System Settings still looks on, but access is refused. Two ways around it:

1. **Reset each time:** click *Reset Entry* in Snaply's permission window, then switch Snaply on again.
2. **Sign with a stable local certificate:** create a self-signed *Code Signing* certificate in Keychain Access (Certificate Assistant → Create a Certificate…), then build with `SIGN_IDENTITY="<its name>" scripts/build-app.sh`. The permission then survives rebuilds.

## Tests

There are two suites.

**Unit tests** (`Tests/SnaplyCoreTests`) cover the pure logic: zone placement and gaps, locked widths and heights, hit testing and spanning, drop targets, display selection and order, next / previous, moving between displays, windows that refuse a size, the editor's tiling rules, typed numbers and undo history, shortcuts (defaults, recorded ones, clashes), layouts per combination of displays, the diagnostic log, and config loading, repair, backup and file watching. They run anywhere, in under a second.

**End-to-end tests** (`Tests/SnaplyAppTests`) drive the real thing: they start a small window in its own process (`SnaplyTestWindow`) and use Snaply's own code on it.

| Test class | Checks |
|---|---|
| `WindowTests` | Setting and reading a frame; the window server agreeing with Accessibility; snapping into each zone; shortcut actions on the focused window; a window that refuses the size; a real ⇧-drag showing zones and snapping on release; a drag without the key only moving the window; drop targets: a plain drag onto a target snapping, beside it only moving, one that starts on a target not snapping, and the trigger key still using the whole zone; dragging a snapped window away restoring its size: during the drag, after a zone-to-zone move, out of a zone at the display edge, and after being dropped back into one |
| `PlatformContractTests` | What Snaply assumes about macOS: the window-list fields, display UUIDs, how the macOS tiling settings are stored and that switching them off is read back, shortcuts registering and firing |
| `AppLogicTests` | App code that needs no other window and no Accessibility access, so it also runs on your Mac: the menu (every item present, one snap item per zone, turning Snaply off and picking a layout being saved, Next Layout, Copy Diagnostics); Settings (bindings, recording a shortcut, the windows laying out); the zone editor driven through its mouse handling (drawing a zone, dragging a shared edge, swapping, undo and redo, typed numbers, locks) |

`WindowTests` and `PlatformContractTests` need Accessibility for the process running them. Without it they are **skipped**, so a plain `swift test` on your Mac runs the unit tests and `AppLogicTests` and reports the rest as skipped. To run them locally:

```bash
scripts/e2e.sh
```

Quit Snaply first, give your terminal Accessibility access, and leave the mouse and keyboard alone while it runs: the tests move the pointer, drag a window and press shortcuts.

Not covered by any test: a real click on the menu or in Settings (the tests call the code behind it), how those windows look, a grant that has gone stale, and more than one real display. Those are still checked by hand with the list below.

## Catching macOS changes

`.github/workflows/macos-compat.yml` runs the end-to-end tests on every macOS version GitHub has a runner for (currently 15 and 26). GitHub's runners have Accessibility granted, which is what makes this possible.

- **On pull requests and pushes** it guards changes to the app.
- **Every Monday** it guards against macOS itself. Runner images are updated weekly, so a macOS update that changes something Snaply relies on fails that run. The run then opens an issue labelled `macos-compat` (or comments on the open one) with the failing checks per macOS version; the log and a screenshot are attached to the run.
- **Every Monday** it also looks for a newer `macos-NN` runner and opens an issue asking to add it.

A failing `PlatformContractTests` check names the assumption that broke; a failing `WindowTests` check with the contract tests green points at behaviour rather than an interface.

The newest macOS usually has no hosted runner for a while, and betas never do. On such a Mac, `scripts/e2e.sh` is the check.

### How the tests were checked

A test that cannot fail proves nothing, so the end-to-end tests were themselves tested before they were trusted:

- **Planted bugs.** 23 bugs were planted in the app code one at a time (window moved but not resized, trigger key inverted, no snap on release, next and previous swapped, size not restored, and so on). The suite failed for every one, on macOS 15 and 26. A 24th, renaming one of the macOS tiling settings, passes as expected: no test can tell whether macOS still honours a setting.
- **Repeats.** The whole suite ran 18 times in a row on each macOS version without a single failure.
- **The failure report.** A run with one planted failure produced the issue text with the failing checks per macOS version.

The first round was worth it: it found a real bug (a window leaving a zone at the display edge did not get its width back), one test that passed for the wrong reason, and three planted bugs nothing noticed. When adding app behaviour, plant the obvious bug and see that a test fails.

## Manual test checklist

On a build with Accessibility granted.

**Permission**
- [ ] First launch shows the permission window; it closes by itself when access is granted.
- [ ] Revoking access dims the icon within a few seconds.
- [ ] Rebuild the app while it runs: the permission window opens saying access stopped working; **Restart Snaply** and **Reset Entry** work.

**Drag**
- [ ] ⇧ + drag a Finder window: zones appear at once on all displays; the one under the pointer is highlighted.
- [ ] Release over a zone: the window fills it with the configured gap.
- [ ] Release on the border between two zones: the window spans both.
- [ ] Release ⇧ before the mouse: nothing happens, the overlay disappears.
- [ ] Press ⇧ only after starting the drag: zones appear.
- [ ] Drag a snapped window away without ⇧: it gets its old size back. From a zone at the right edge, the width comes back when you drop it.
- [ ] ⇧ + drag-selecting text or resizing a window: no overlay.
- [ ] With drop targets on: a drag without ⇧ shows a target per zone; dropping on one snaps, beside it only moves; ⇧ still shows whole zones.
- [ ] Repeat with Safari, a Chromium browser, an Electron app, Terminal and a fixed-size window (System Settings).

**Shortcuts**
- [ ] ⌃⌥1…n move the focused window to each zone; ⌃⌥→ / ← cycle and wrap.
- [ ] A shortcut right after a drag snap: the window stays in the second zone.
- [ ] A missing zone number and a full-screen window beep.
- [ ] Changing the modifiers in Settings takes effect immediately.
- [ ] Record a shortcut for a zone above 9 and for Next Layout; both work, and the layout's zones flash on switching.
- [ ] Record keys another action uses: they move, Settings says who lost them, and the old action no longer reacts.
- [ ] Close Settings while recording: all shortcuts work again.

**Editor**
- [ ] Draw, move, swap, resize, split, renumber, delete; edges stick to neighbours and fractions.
- [ ] Type X, Y, W and H for a zone, leaving a field with Tab and with a click; neighbours follow in a tiled layout.
- [ ] ⌘Z and ⇧⌘Z step through every kind of change.
- [ ] Lock Width and Lock Height, alone and together; the caption says when a lock is not in effect on this display.
- [ ] Save applies immediately; Cancel and esc discard.

**Config**
- [ ] Edit `gap` in `config.json`: applied without a restart.
- [ ] Break the JSON: warning in the menu, the app keeps working, the file is unchanged.

**Displays**
- [ ] Each display keeps its own layout; unplugging and re-plugging keeps the assignment.
- [ ] Drag a window from one display into a zone on another with a different resolution.
- [ ] ⌃⌥↓ / ⌃⌥↑ move a snapped and an unsnapped window to the other display; with one display the keys reach other apps.
- [ ] With layouts per combination on: choose a layout for the laptop panel beside a monitor, unplug, choose another, plug back in.

**Diagnostics**
- [ ] With the log on, a snap adds lines; **Copy Diagnostics** gives a report without window titles, app names or your account name.

## Known gaps

| Gap | Possible direction |
|---|---|
| Several displays are tested as logic only (display order, moving a window across, layouts per combination), never on two real displays: CI runners have one | A virtual second display on the runner, if macOS offers a supported way |
| The menu and editor tests call the code behind a click, not a click on screen | Drive the status item and the editor with synthetic events, as `WindowTests` does for drags |
| No automatic check on the newest macOS until GitHub offers a runner | `scripts/e2e.sh` by hand, or a self-hosted runner |
| No action for moving a window to another desktop (Space) | macOS has no interface for it: the private calls are refused for other apps' windows since macOS 14.5, and the other routes need System Integrity Protection disabled. Simulating the gesture (hold the title bar, press ⌃→) was tried and dropped: it takes the pointer, and a press started from a shortcut is easily taken for a control-click. Revisit if macOS offers a supported way |
| English only | String catalog |
| Legacy shortcut API (Carbon) | Still what current tools rely on; isolated in `HotkeyManager` |
