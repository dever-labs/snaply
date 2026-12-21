# Quality goals

The motivation for Snaply is frustration with existing snapping tools getting into a bad state. The quality goals are ordered accordingly.

| Priority | Goal | What it means concretely |
|---|---|---|
| 1 | **Reliability** | A snap either lands the window in the zone or leaves it where it was. No stuck overlays, no half-applied frames, no state that needs a restart to clear. |
| 2 | **Never in the way** | Snaply cannot delay, swallow or alter mouse and keyboard input. A hung app cannot freeze Snaply, and Snaply cannot freeze the pointer. |
| 3 | **Recoverability** | A broken config file, a revoked permission or a display change must not break the app; it keeps running on the last good state and says what is wrong. |
| 4 | **Transparency** | Small enough to read in an afternoon; no private APIs; behaviour and data locations documented. |
| 5 | **Low footprint** | Idle when nothing is dragged. No polling of windows in the background. |

How each goal is achieved is described in [solution strategy](../04-solution-strategy/strategy.md) and tested against the scenarios in [quality requirements](../10-quality-requirements/scenarios.md).
