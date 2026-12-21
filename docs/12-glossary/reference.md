# Quick reference

## Default shortcuts

| Keys | Action |
|---|---|
| ⇧ + drag a window | Show zones; release to snap |
| ⌃⌥1 … ⌃⌥9 | Focused window to zone 1 … 9 |
| ⌃⌥→ / ⌃⌥← | Focused window to next / previous zone |

## Zone editor

| Keys | Action |
|---|---|
| Drag on empty space | New zone |
| Drag zone / edge | Move / resize |
| 1 – 9 | Renumber selected zone |
| ⌫ | Delete selected zone |
| ⏎ or ⌘S | Save |
| esc | Cancel |

## Files and identifiers

| What | Where |
|---|---|
| App | `/Applications/Snaply.app` |
| Config | `~/Library/Application Support/Snaply/config.json` |
| Bundle id | `com.deverlabs.snaply` |
| Source repository | `github.com/dever-labs/snaply` |
| Cask | `dever-labs/homebrew-tap` → `Casks/snaply.rb` |

## Useful commands

Reset Snaply's Accessibility entry:

```bash
tccutil reset Accessibility com.deverlabs.snaply
```

Show how the installed app is signed:

```bash
codesign -dv --verbose=2 /Applications/Snaply.app
```

Verify a downloaded release against its build provenance:

```bash
gh attestation verify Snaply-<version>.zip --repo dever-labs/snaply
```
