# Concept: security and privacy

Snaply asks for Accessibility access, one of the most powerful permissions on macOS. This page states exactly what it does with it.

## What the permission technically allows

An app with Accessibility access can read the UI of other apps (including text on screen), drive their controls, and observe keyboard events. macOS cannot grant "only move windows".

## What Snaply actually uses

| Capability | Used? | Where |
|---|---|---|
| Read a window's **position, size, role, full-screen flag** | Yes | `AXWindow` in `Platform.swift` |
| **Set** a window's position and size | Yes | `AXWindow.setFrame` |
| Read / toggle the app-level `AXEnhancedUserInterface` flag | Yes, restored immediately | `AXWindow.setFrame` |
| Read window titles, text, or any other UI content | **No** | — |
| Press buttons, type, or otherwise drive other apps | **No** | — |
| See key presses | **No.** The event monitor is registered for mouse down / dragged / up and `flagsChanged` (modifier state) only. Shortcuts are Carbon hot keys, which deliver only the registered combinations. | `DragSnapController.start`, `HotkeyManager` |
| Modify or block input | **Impossible by construction**: global monitors receive copies | |
| Screen content | **No.** No Screen Recording permission; window titles are never requested from `CGWindowList` | `WindowServer` |

The complete list of AX attributes touched: `AXFocusedWindow`, `AXMainWindow`, `AXWindows`, `AXRole`, `AXPosition`, `AXSize`, `AXFullScreen`, `AXEnhancedUserInterface`. All in one file, which makes this auditable.

## Data

| Data | Stored | Leaves the machine |
|---|---|---|
| Layouts and settings | `config.json` in the user's Library | Never |
| Pre-snap window sizes | In memory, keyed by window id, pruned | Never |
| "macOS tiling prompt answered" flag | Snaply's own preferences (`com.deverlabs.snaply`) | Never |
| Logs, analytics, crash reports | None written by Snaply | Never |

Snaply opens **no network connections**. It has no update checker; updates arrive through Homebrew.

## Changes outside its own data

Exactly one, and only when the user chooses **Turn Off** in the macOS tiling prompt or in Settings: three keys in the `com.apple.WindowManager` preferences (`EnableTilingByEdgeDrag`, `EnableTopTilingByEdgeDrag`, `EnableTilingOptionAccelerator`) are set to off. This is the same as switching off the three drag options under System Settings → Desktop & Dock, and can be undone there. See `SystemTiling.swift`.

## Attack surface

| Vector | Assessment |
|---|---|
| **Malicious `config.json`** | Parsed with `JSONDecoder` into fixed types, then sanitized (clamped numbers, bounded sizes). It contains no paths, commands or code. Worst case is odd zones. |
| **Dependencies** | None beyond Apple frameworks. |
| **Subprocesses** | One, on user request: `/usr/bin/tccutil reset Accessibility com.deverlabs.snaply` (absolute path, fixed arguments). |
| **Tampered binary** | Hardened runtime is on. With a real signing identity macOS invalidates the Accessibility grant if the code changes. With ad-hoc signing the cask's checksum is the only integrity check — see below. |
| **Privilege** | Runs as the user. No root, no helper, no entitlements. |

## Supply chain

- Release builds happen only in GitHub Actions from a tagged commit; third-party actions are pinned by commit SHA.
- Each release zip gets a **build provenance attestation** (`actions/attest-build-provenance`), verifiable with `gh attestation verify`.
- The cask pins the zip's **SHA-256**.
- Signing certificate and tokens are GitHub secrets, imported into a temporary keychain on the runner.

## Known weaknesses

- Without a Developer ID and notarization, Gatekeeper is bypassed by the cask removing the quarantine flag. Trust then rests on GitHub, the tap and the checksum.
- No long-lived GitHub token is stored. Release Please and the cask update each mint a one-hour token of the org's `dever-labs-release` GitHub App, scoped to the one repository they write (`snaply`, `homebrew-tap`). The App's key never leaves OpenBao; the workflow only asks OpenBao to sign, and OpenBao only accepts that request from these workflow files (and, for the tap, only from the `release-publish` environment on `v*` tags).
- Not sandboxed (unavoidable for this kind of tool).

## Reviewing it yourself

Search the sources for `AXUIElement`, `addGlobalMonitorForEvents`, `Process(` and `URLSession` (the last has no matches). The app target is about 2,100 lines.
