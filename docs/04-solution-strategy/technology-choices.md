# Technology choices

| Area | Choice | Why | Alternative considered |
|---|---|---|---|
| Language | Swift 5 language mode | Native access to AppKit and AX with no runtime to ship | Electron or Tauri: far too heavy for a background agent, and AX would still need native code |
| Build | Swift Package Manager + shell script for the bundle | Text-only project, trivially reproducible in CI | Xcode project: opaque file format, harder to review |
| UI for menu, overlay, editor | AppKit | Borderless click-through windows, custom drawing and precise mouse handling are AppKit strengths | SwiftUI canvas: less control over window levels and event handling |
| UI for Settings and the permission window | SwiftUI hosted in `NSWindow` | Forms are short to write and look native | |
| Global shortcuts | Carbon `RegisterEventHotKey` | No permission, consumes the key, cannot leak other keystrokes | Event tap: needs to sit in the input path |
| Drag observation | `NSEvent` global + local monitors | Observe-only | `CGEventTap`: can be disabled by the system on timeout and can delay input |
| Window movement | Accessibility API | The only public way | Private `CGS`/SkyLight calls: fragile across macOS versions |
| Config | One pretty-printed JSON file | Human-editable, diffable, easy to back up | `UserDefaults`: awkward to edit by hand, harder to share |
| Launch at login | `SMAppService.mainApp` | Current API, user-visible in System Settings | LaunchAgent plist written by the app |
| Dependencies | None | Small attack surface for an app with Accessibility access | Sparkle, KeyboardShortcuts, etc. |
