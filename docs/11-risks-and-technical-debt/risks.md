# Risks

| # | Risk | Likelihood | Impact | Mitigation / status |
|---|---|---|---|---|
| R1 | **Only informally exercised end to end.** The core is unit tested; drag snapping has been confirmed working in real use on one Mac (one 5120 × 1440 display). The full manual checklist — multiple displays, the apps listed there, shortcuts after a drag, the editor — has not been run. | — | Medium until done | Run the [manual checklist](../08-crosscutting-concepts/testing.md) before the first release. |
| R2 | **Ad-hoc signed releases lose the Accessibility grant on every update.** | Certain without a certificate | High (bad first impression, the exact problem Snaply targets) | Configure `CSC_LINK`. *Reset Entry* button as fallback. [ADR-006](../09-architecture-decisions/adr-006-signing-and-distribution.md). |
| R3 | **A release published while the repository is private** puts a cask in the public tap that nobody can download. | Certain while private | Blocks distribution | Make the repo public before merging the first release PR. |
| R4 | **macOS changes** to Accessibility, window list or TCC behaviour in a future version. | Medium over years | Medium–high | Public APIs only; all OS contact is in `Platform.swift`. |
| R5 | **Apps that fight back**: windows that re-apply their own frame repeatedly, or report frames inconsistently. | Low–medium | Low (that app snaps badly) | Rechecks for 1 s after a snap; size-refusal handling. Add per-app notes as they are found. |
| R6 | **macOS' built-in tiling competes on the same drop** (edge drag, Option-drag). Observed in first use. | High with default macOS settings | Medium (flicker; window briefly tiled by the system) | Snap is re-applied for up to 1 s; Snaply offers once, and in Settings, to turn the macOS feature off. |
| R7 | **Carbon hot key API is legacy.** | Low near term | Medium | Still what current tools rely on; isolated in `HotkeyManager`. |
| R8 | **Restoring size mid-drag** can leave the pointer outside a window that became narrower. | Medium | Cosmetic | Setting to turn it off. |
| R9 | **Homebrew tightening rules** for casks that strip quarantine in third-party taps. | Low–medium | Medium | Developer ID + notarization removes the need. |
| R10 | **Frame-based window matching** picks a twin window with an identical frame. | Low | Low | Focused-window fallback; see [ADR-003](../09-architecture-decisions/adr-003-window-server-drag-detection.md). |
