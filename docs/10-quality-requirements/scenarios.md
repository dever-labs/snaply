# Quality scenarios

Concrete, checkable statements. "Verified by" says how each is (or is to be) confirmed.

| # | Quality | Scenario | Expected | Verified by |
|---|---|---|---|---|
| Q1 | Reliability | User ⇧-drags a window and releases over zone 2 | Window frame equals the zone frame within 1 pt, or is anchored to it if the app refuses the size | Manual checklist; frame maths by unit tests |
| Q2 | Reliability | An app, or macOS' own tiling, repositions the window on mouse-up | Within 1 s the window is back in the zone | Manual |
| Q3 | Reliability | The dragged app is unresponsive | The pointer and overlay keep moving; the snap is skipped after at most ~0.5 s per AX call | Manual (e.g. app stopped with `kill -STOP`) |
| Q4 | Non-intrusive | User types, clicks and drags in other apps for an hour without the trigger key | Snaply makes no AX calls and one window-list query per mouse press; a drag that moves no window is given up on after 24 pt | Code review of `DragSnapController` |
| Q4b | Responsiveness | User starts a Shift-drag of a window | Zones are on screen with the first frame in which the window has moved | Manual |
| Q5 | Non-intrusive | Snaply's main thread is blocked for 2 s | No input is delayed or lost system-wide | By construction (ADR-002) |
| Q6 | Recoverability | User saves `config.json` with a syntax error | App keeps the previous behaviour; menu shows a warning; file unchanged | Unit test `testInvalidFileIsReportedAndLeftAlone` + manual |
| Q7 | Recoverability | `config.json` contains a zone reaching outside the display and a duplicate id | Zone is clamped; duplicate dropped; app runs | Unit test `testSanitizeRepairsBadValues` |
| Q8 | Recoverability | Accessibility is revoked while Snaply runs | Within 2 s the icon dims and drag monitoring stops; granting again resumes without restart | Manual |
| Q9 | Recoverability | Another app already owns ⌃⌥3 | Other shortcuts work; Settings names ⌃⌥3 as taken | Manual |
| Q10 | Reliability | A display is unplugged during a drag | Overlay disappears; no crash; next drag uses the new arrangement | Manual |
| Q11 | Usability | User wants "large left, two stacked right" | Achievable in the editor in under 30 seconds without documentation | Manual |
| Q12 | Usability | Same layout on a 16:9 laptop and a 21:9 monitor | Zones keep their proportions on both | Unit tests (normalized placement) |
| Q13 | Transparency | Reviewer asks what the app reads from other apps | Answerable from one file (`Platform.swift`) and one doc page | Code review |
| Q14 | Maintainability | A new template is added | One function in `Templates.swift`; an existing test checks it is valid and covers the display | Unit test `testTemplatesAreValidAndCoverTheDisplay` |
| Q15 | Deployment | A release is published | Zip on the release, attestation created, cask updated, with no manual step | Release workflow run |
