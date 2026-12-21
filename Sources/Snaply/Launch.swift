import AppKit

/// Entry point of the menu bar agent. The app's code lives in this library so
/// tests can load it; the executable only calls `run()`.
public enum SnaplyApplication {
    public static func run() -> Never {
        // Only one copy may run: two would both react to every drag and shortcut.
        if let bundleID = Bundle.main.bundleIdentifier,
            NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).contains(where: {
                $0.processIdentifier != ProcessInfo.processInfo.processIdentifier
            })
        {
            exit(0)
        }

        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
        exit(0)
    }
}
