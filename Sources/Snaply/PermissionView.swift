import AppKit
import SwiftUI

/// Shown until Snaply has Accessibility access, which macOS requires for
/// moving other apps' windows.
struct PermissionView: View {
    /// macOS lists Snaply as allowed but refuses its calls.
    var stale = false
    var openSettings: () -> Void
    var resetPermission: () -> Void
    var restart: () -> Void = {}
    var quit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "rectangle.split.3x1.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(stale ? "Snaply's Accessibility access stopped working" : "Snaply needs Accessibility access")
                        .font(.title3.weight(.semibold))
                    Text(
                        stale
                            ? "macOS lists Snaply as allowed but refuses its requests, so windows can no longer be snapped. This happens when the app was updated or replaced while it was running."
                            : "macOS only lets apps move and resize other apps' windows with this permission.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if stale {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Restart Snaply. That alone is often enough", systemImage: "1.circle")
                    Label("Still here? Reset the entry, then turn Snaply on again in the list", systemImage: "2.circle")
                    Label("This window closes by itself once access works", systemImage: "3.circle")
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Open Privacy & Security → Accessibility", systemImage: "1.circle")
                    Label("Turn on Snaply in the list", systemImage: "2.circle")
                    Label("This window closes by itself once access is granted", systemImage: "3.circle")
                }
            }

            HStack {
                ProgressView().controlSize(.small)
                Text("Waiting for access…").foregroundStyle(.secondary)
            }

            Divider()

            Text("Snaply is already switched on in the list but this window stays open? That happens after an update when macOS still holds the entry for the old version. Reset the entry, then turn Snaply on again.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Button("Quit Snaply", action: quit)
                Spacer()
                Button("Reset Entry", action: resetPermission)
                if stale {
                    Button("Restart Snaply", action: restart)
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button("Open Accessibility Settings", action: openSettings)
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(20)
        .frame(width: 480)
    }
}

enum PermissionActions {
    static func openSettings() {
        // Makes macOS add Snaply to the list (switched off) if it is not there yet.
        Accessibility.requestTrust()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Starts a fresh copy of the app and ends this one.
    static func restart() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = ["-n", Bundle.main.bundlePath]
        try? process.run()
        process.waitUntilExit()
        NSApp.terminate(nil)
    }

    /// Drops this app's own Accessibility entry so a stale one from an older
    /// build stops shadowing the current build.
    static func resetEntry() {
        guard let bundleID = Bundle.main.bundleIdentifier else { return }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
        process.arguments = ["reset", "Accessibility", bundleID]
        try? process.run()
        process.waitUntilExit()
        openSettings()
    }
}
