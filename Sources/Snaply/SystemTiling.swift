import Foundation

/// macOS has its own window tiling (System Settings > Desktop & Dock). It
/// reacts to the same drags Snaply does: a window dragged to a screen edge or
/// the menu bar, or dragged with Option held, gets a system tiling preview and
/// is tiled by the system on release. Snaply only observes input and cannot
/// suppress that, so the two fight over the window unless the macOS feature
/// is switched off.
enum SystemTiling {
    private static let domain = "com.apple.WindowManager" as CFString

    /// The three drag triggers, as named in System Settings.
    static let triggers: [(key: String, title: String)] = [
        ("EnableTilingByEdgeDrag", "Drag windows to screen edges to tile"),
        ("EnableTopTilingByEdgeDrag", "Drag windows to menu bar to fill screen"),
        ("EnableTilingOptionAccelerator", "Hold ⌥ key while dragging windows to tile"),
    ]

    /// The triggers that are currently on. The keys are absent until the user
    /// changes them, and absent means on.
    static var enabledTriggers: [String] {
        CFPreferencesAppSynchronize(domain)
        return triggers.filter { (CFPreferencesCopyAppValue($0.key as CFString, domain) as? Bool) ?? true }.map(\.title)
    }

    static var isEnabled: Bool { !enabledTriggers.isEmpty }

    /// Same effect as switching the three options off in System Settings.
    static func disable() {
        for trigger in triggers {
            CFPreferencesSetAppValue(trigger.key as CFString, kCFBooleanFalse, domain)
        }
        CFPreferencesAppSynchronize(domain)
    }
}
