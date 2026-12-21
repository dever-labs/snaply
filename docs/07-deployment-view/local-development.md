# Deployment: local development

Requirements: macOS 13+, Xcode or the Swift toolchain (Swift 5.9 or later).

## Everyday commands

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
| `VERSION` | `0.0.0-dev` | Written to `CFBundleShortVersionString` |
| `ARCHS` | `arm64 x86_64` | Set `ARCHS=arm64` for a faster local build |
| `SIGN_IDENTITY` | `-` (ad-hoc) | Name or hash of a code signing identity |
| `BUILD_NUMBER` | `1` | `CFBundleVersion` |
| `SECURE_TIMESTAMP` | off | `1` adds Apple's secure timestamp to the signature (needed for notarization, needs network) |

## The Accessibility grant during development

An ad-hoc signature changes with every build, so macOS treats each rebuild as a different app: the switch in System Settings still looks on, but access is refused. Two ways around it:

1. **Reset each time:** click *Reset Entry* in Snaply's permission window, then switch Snaply on again.
2. **Sign with a stable local certificate (recommended):** create a self-signed *Code Signing* certificate in Keychain Access (Certificate Assistant → Create a Certificate…, type *Code Signing*), then build with

   ```bash
   SIGN_IDENTITY="My Local Signing" scripts/build-app.sh
   ```

   The grant then survives rebuilds.

## Regenerating the icon

```bash
swift scripts/make-icon.swift
```

Draws the icon with CoreGraphics and writes `Resources/AppIcon.icns`.

## Running without a bundle

`swift run Snaply` works for quick checks, but the process has no bundle id: the Accessibility grant then belongs to the terminal, launch at login is unavailable, and the single-instance guard is inactive. Prefer the bundle.

## Repository layout

```
Package.swift
Sources/SnaplyCore/     pure logic
Sources/Snaply/         the app
Tests/SnaplyCoreTests/  unit tests
Resources/              Info.plist template, icon
scripts/                build-app.sh, generate-cask.sh, make-icon.swift
.github/workflows/      ci, release-please, release
docs/                   this documentation
```
