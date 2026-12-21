# Quality tree

```mermaid
mindmap
  root((Snaply quality))
    Reliability
      Snap lands or nothing changes
      No stuck overlay
      Survives uncooperative apps
      Survives display changes
    Non-intrusiveness
      No input latency
      No swallowed events
      Idle when not dragging
    Recoverability
      Broken config tolerated
      Permission loss handled
      Shortcut conflicts reported
    Transparency
      No private APIs
      No network
      Small, documented code
    Usability
      Free-form zones
      Works without reading docs
      Keyboard and mouse paths
    Maintainability
      Pure tested core
      One writer of config
      Reproducible build
```

| Quality | Sub-quality | Main mechanism |
|---|---|---|
| Reliability | Snap lands or nothing changes | Read-back after `setFrame`, recheck after drag |
| | No stuck overlay | Overlay hidden on every gesture boundary |
| | Uncooperative apps | 0.5 s AX timeout, size-refusal handling |
| Non-intrusiveness | No latency / swallowed events | Observe-only monitors, Carbon hot keys |
| | Idle | No timers except the 1.5 s trust check; sampling only during relevant drags |
| Recoverability | Broken config | `.invalid` result keeps last good state |
| | Permission | Trust polling, permission window, reset button |
| Transparency | | Public APIs only, zero dependencies, this documentation |
| Usability | Free-form zones | Full-screen editor with snapping, splitting, templates |
| Maintainability | | `SnaplyCore` + unit tests; `AppDelegate.apply` as single write path |
