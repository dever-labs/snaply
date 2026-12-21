# Glossary

| Term | Meaning |
|---|---|
| **Zone** | A rectangle on a display that a window can be snapped into. Has an integer id. |
| **Zone id** | The number shown in the overlay; ids 1–9 are addressable by shortcut. |
| **Layout** | A named set of zones. |
| **Template** | A built-in layout offered in the editor as a starting point. |
| **Snap** | Move and resize a window so it fills a zone (or the union of several). |
| **Span** | Snapping to several adjacent zones at once by dropping near their shared border. |
| **Trigger key** | The modifier held during a drag to show zones (default Shift). |
| **Overlay** | The translucent preview of zones shown during a drag. |
| **Gesture** | One left-mouse-down to mouse-up sequence as tracked by `DragSnapController`. |
| **Candidate** | A window that was under the pointer at mouse-down and might be the one being moved. |
| **Gap** | Space in points between zones and at the display edge. |
| **Visible frame** | A display's area minus menu bar and Dock; zones are relative to it. |
| **Placed zone** | A zone resolved to points on a specific display (`PlacedZone`). |
| **Accessibility (AX)** | The macOS API and permission for inspecting and controlling other apps' UI. |
| **TCC** | *Transparency, Consent and Control*: the macOS subsystem that stores privacy grants such as Accessibility. |
| **Window server** | The macOS process that owns all windows on screen; queried via `CGWindowList`. |
| **Agent app** | An app with `LSUIElement`: no Dock icon, typically a menu bar item. |
| **Ad-hoc signature** | A code signature without a certificate; its identity is the hash of the binary. |
| **Designated requirement** | The rule macOS derives from a signature to recognise "the same app" later. |
| **Notarization** | Apple's malware scan of a Developer ID signed app, required to pass Gatekeeper. |
| **Cask** | A Homebrew recipe for installing a macOS app. |
| **Tap** | A third-party Homebrew repository, here `dever-labs/homebrew-tap`. |
| **arc42** | The template this documentation follows. |
