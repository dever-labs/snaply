# Technical constraints

| Constraint | Consequence |
|---|---|
| **macOS has no public API to move another app's window except Accessibility (AX)** | Snaply needs the user to grant Accessibility access. Without it nothing can be snapped. |
| **Accessibility access is impossible inside the App Sandbox** | Snaply is not sandboxed and cannot be distributed through the Mac App Store. Distribution is a direct download via Homebrew. |
| **AX calls are synchronous IPC into the target app** | A busy app blocks the caller. Snaply sets a process-wide 0.5 s messaging timeout and avoids AX entirely while a drag is in flight. |
| **macOS ties the Accessibility grant to the app's code signature** | With ad-hoc signing every build has a different identity, so the grant is lost on every update. A stable signing certificate is needed for a good update experience. See [ADR-006](../09-architecture-decisions/adr-006-signing-and-distribution.md). |
| **Two coordinate systems** | AppKit (`NSScreen`, `NSEvent`) has its origin bottom-left; AX and CoreGraphics window lists have it top-left. All logic runs in the top-left space; conversion happens once at the boundary. |
| **macOS 13 or later** | Required by `SMAppService` (launch at login) and the SwiftUI form style used in Settings. |
| **Swift Package, no Xcode project** | The app bundle is assembled by `scripts/build-app.sh`. Anything Xcode would do implicitly (Info.plist, icon, signing) is explicit in that script. |
| **No third-party dependencies** | Only Apple frameworks: AppKit, SwiftUI, ApplicationServices, Carbon (hot keys), ServiceManagement. |
