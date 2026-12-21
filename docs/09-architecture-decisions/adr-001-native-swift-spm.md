# ADR-001: Native Swift app built as a Swift package

## Context

Other Dever Labs desktop tools (Postly) are Electron apps. Snaply is a background agent whose whole job is calling macOS window APIs. It should start instantly, idle at zero CPU and be small enough to audit, because it holds Accessibility access.

## Decision

Write Snaply in Swift against AppKit, with SwiftUI only for forms. Structure it as a Swift package with a pure `SnaplyCore` library and an executable target. Assemble the `.app` with a shell script instead of an Xcode project.

## Consequences

- No runtime to ship; the binary is a few hundred kilobytes and has no third-party code.
- The project is plain text: reviewable diffs, simple CI (`swift test`, one script).
- macOS only. A Windows or Linux version would share nothing but the config format — acceptable, since those platforms have FancyZones and tiling compositors.
- What Xcode does implicitly (Info.plist, icon compilation, signing) is explicit in `scripts/build-app.sh` and has to be maintained there.
- No Interface Builder, asset catalogs or SwiftUI previews.
