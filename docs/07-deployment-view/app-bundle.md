# Deployment: the app bundle

```
Snaply.app/
└── Contents/
    ├── Info.plist
    ├── MacOS/
    │   └── Snaply            universal binary (arm64 + x86_64)
    ├── Resources/
    │   └── AppIcon.icns
    └── _CodeSignature/
```

| Property | Value |
|---|---|
| Bundle id | `com.deverlabs.snaply` |
| `LSUIElement` | `true` — agent app: no Dock icon, no app switcher entry |
| Minimum macOS | 13.0 |
| Sandbox | Off (required for Accessibility) |
| Hardened runtime | On (`codesign --options runtime`) |
| Entitlements | None |
| Embedded frameworks / helpers | None; the Swift runtime ships with macOS |
| Size | Well under 1 MB of code |

## On the user's machine

```mermaid
flowchart TB
    subgraph mac["User's Mac"]
        app["/Applications/Snaply.app"]
        cfg["~/Library/Application Support/Snaply/config.json"]
        tcc["TCC database: Accessibility grant for com.deverlabs.snaply"]
        login["Login Items: Snaply (optional)"]
        proc(("Snaply process<br/>one per login session"))
    end
    app --> proc
    proc <--> cfg
    tcc -. allows AX calls .-> proc
    login -. starts at login .-> proc
```

Nothing is installed outside these places: no kernel or system extensions, no LaunchDaemons, no privileged helper.

## Uninstalling

`brew uninstall --zap snaply` quits the app and removes the bundle and the config folder. The Accessibility entry can be removed in System Settings, or with `tccutil reset Accessibility com.deverlabs.snaply`.
