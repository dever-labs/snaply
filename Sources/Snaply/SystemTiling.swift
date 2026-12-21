import Foundation

/// macOS has its own window tiling (Desktop & Dock settings). Dragging a
/// window to a screen edge makes the system tile it on release, which competes
/// with dropping the same window into a Snaply zone that touches that edge.
enum SystemTiling {
    private static let domain = "com.apple.WindowManager" as CFString
    private static let edgeDragKeys = ["EnableTilingByEdgeDrag", "EnableTopTilingByEdgeDrag"]

    /// True if macOS tiles windows dragged to a screen edge. The keys are
    /// absent until the user changes them, and absent means on.
    static var edgeDragEnabled: Bool {
        CFPreferencesAppSynchronize(domain)
        return edgeDragKeys.contains { key in
            (CFPreferencesCopyAppValue(key as CFString, domain) as? Bool) ?? true
        }
    }

    /// Same effect as switching off "Drag windows to screen edges to tile" and
    /// "Drag windows to menu bar to fill screen" in System Settings.
    static func disableEdgeDrag() {
        for key in edgeDragKeys {
            CFPreferencesSetAppValue(key as CFString, kCFBooleanFalse, domain)
        }
        CFPreferencesAppSynchronize(domain)
    }
}
