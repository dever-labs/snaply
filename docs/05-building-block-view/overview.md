# Building blocks: overview

Level 1: two modules and a test target.

```mermaid
flowchart TB
    subgraph app["Snaply (executable, AppKit + SwiftUI)"]
        delegate[AppDelegate<br/>composition root, menu]
        drag[DragSnapController]
        hotkeys[HotkeyManager]
        engine[SnapEngine]
        overlay[OverlayController]
        editor[ZoneEditor]
        settings[SettingsView / SettingsModel]
        perm[PermissionView]
        platform[Platform<br/>Screens · WindowServer · AXWindow]
    end
    subgraph core["SnaplyCore (library, Foundation + CoreGraphics only)"]
        models[Models<br/>Zone · Layout · Config]
        geometry[Geometry · EditorGeometry]
        templates[Templates]
        store[ConfigStore]
    end
    tests[SnaplyCoreTests]

    delegate --> drag & hotkeys & engine & overlay & editor & settings & perm
    drag --> engine & overlay & platform
    hotkeys --> delegate
    engine --> platform
    app --> core
    tests --> core
```

| Module | Path | Depends on | Purpose |
|---|---|---|---|
| `SnaplyCore` | `Sources/SnaplyCore` | Foundation, CoreGraphics | Data model, all geometry, config load/save/repair, templates. No UI, no OS services. |
| `Snaply` | `Sources/Snaply` | `SnaplyCore`, AppKit, SwiftUI, ApplicationServices, Carbon, ServiceManagement | Everything that touches macOS. |
| `SnaplyCoreTests` | `Tests/SnaplyCoreTests` | `SnaplyCore`, XCTest | Unit tests for the core. |

The rule: if a piece of logic can be written without importing AppKit, it belongs in `SnaplyCore` and gets a test.

Details: [SnaplyCore](snaply-core.md) · [Snaply app](snaply-app.md)
