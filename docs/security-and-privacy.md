# Security and privacy

Snaply asks for Accessibility access, one of the most powerful permissions on macOS. An app holding it could read other apps' interfaces, including text on screen, and drive their controls. macOS cannot grant "only move windows", so this page states exactly what Snaply does with it.

## What Snaply uses

| Capability | Used? |
|---|---|
| Read a window's **position, size, role and full-screen flag** | Yes |
| **Set** a window's position and size | Yes |
| Toggle an app's `AXEnhancedUserInterface` flag during a move | Yes, restored immediately |
| Read window titles, text or any other content | **No** |
| Press buttons, type, or otherwise drive other apps | **No**, with one exception that only runs when you invoke it: see *Produce input* |
| Produce input | **Only for the experimental Next / Previous Desktop action.** macOS has no way to ask for a window to change desktop, so Snaply performs the gesture a person would: a mouse press on the window's top edge, the system's own "move left / right a space" shortcut, and a release. That is one mouse press and one key press per use, in `Sources/Snaply/DesktopMover.swift`. The action has no shortcut until you record one; without using it Snaply never produces input |
| See key presses | **No.** The event monitor is registered for mouse down / dragged / up and modifier changes only. Shortcuts are delivered by the system, and only the registered combinations |
| Change or block your own input | **Not possible:** global monitors receive copies |
| See screen content | **No.** No Screen Recording permission; window titles are never requested |

All Accessibility calls are in one file, `Sources/Snaply/Platform.swift`. The attributes touched are `AXFocusedApplication` (only to check that access works), `AXFocusedWindow`, `AXMainWindow`, `AXWindows`, `AXRole`, `AXPosition`, `AXSize`, `AXFullScreen` and `AXEnhancedUserInterface`.

## Data

| Data | Where | Leaves the Mac |
|---|---|---|
| Layouts and settings | `config.json` in your Library | Never |
| Diagnostic log, only while `diagnostics` is on | `~/Library/Logs/Snaply/snaply.log` and one older `snaply.log.1`, 256 KB each at most, readable by you only. Holds what Snaply decided and window frames; no titles, app names or text | Never. **Copy Diagnostics** puts the last 200 lines on the clipboard when you choose it |
| Pre-snap window sizes | In memory only | Never |
| "macOS tiling question answered" flag | Snaply's own preferences | Never |
| Logs, analytics, crash reports | Not written | — |

Snaply opens **no network connections**. There is no update checker; updates come through Homebrew.

## The one change outside its own data

Only when you choose **Turn Off** in the macOS tiling question or in Settings: three keys in the `com.apple.WindowManager` preferences (`EnableTilingByEdgeDrag`, `EnableTopTilingByEdgeDrag`, `EnableTilingOptionAccelerator`) are set to off. That is the same as switching off the three drag options under System Settings → Desktop & Dock, and can be undone there.

## Attack surface

| Vector | Assessment |
|---|---|
| A crafted `config.json` | Decoded into fixed types and sanitized. It holds no paths, commands or code; the worst case is odd zones. |
| Dependencies | None beyond Apple frameworks. |
| Subprocesses | Two, each only on a click, with fixed paths and arguments. *Reset Entry*: `/usr/bin/tccutil reset Accessibility com.deverlabs.snaply`. *Restart Snaply*: `/usr/bin/open -n` with the app's own path. |
| Privilege | Runs as you. No root, no helper tool, no entitlements. Hardened runtime is on. |
| Sandbox | Off — unavoidable for a tool that moves other apps' windows. |

## Release integrity

- Releases are built only by GitHub Actions from a tagged commit; third-party actions are pinned to commit SHAs.
- Each release archive has a build provenance attestation: `gh attestation verify Snaply-<version>.zip --repo dever-labs/snaply`.
- The Homebrew cask pins the archive's SHA-256.
- No long-lived GitHub token is stored; see [releasing](releasing.md#github-tokens).
- A build that is not notarized by Apple starts because the cask removes the quarantine flag. Trust then rests on GitHub, the tap, the checksum and the attestation. See [signing](releasing.md#signing).

## Checking it yourself

Search the sources for `AXUIElement`, `addGlobalMonitorForEvents`, `Process(` and `URLSession` (the last has no matches). The app target is about 2,500 lines.
