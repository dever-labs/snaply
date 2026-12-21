# Architecture decisions

| ADR | Decision | Status |
|---|---|---|
| [001](adr-001-native-swift-spm.md) | Native Swift app built as a Swift package, no Xcode project | Accepted |
| [002](adr-002-observe-only-event-monitoring.md) | Observe input with `NSEvent` monitors instead of an event tap | Accepted |
| [003](adr-003-window-server-drag-detection.md) | Detect window moves from the window server, use Accessibility only to act | Accepted |
| [004](adr-004-carbon-hotkeys.md) | Global shortcuts through Carbon hot keys | Accepted |
| [005](adr-005-normalized-zones-json-config.md) | Normalized zones with integer ids in one JSON file | Accepted |
| [006](adr-006-signing-and-distribution.md) | Homebrew cask from GitHub releases; signing optional but strongly recommended | Accepted, signing identity open |

Format: context, decision, consequences.
