import AppKit
import SnaplyCore

/// The app's one diagnostic log. Off unless `diagnostics` is on in the config.
enum Log {
    static let shared = DiagnosticLog()

    static func write(_ message: @autoclosure () -> String) {
        shared.log(message())
    }

    static func describe(_ rect: CGRect) -> String {
        "(\(Int(rect.minX)),\(Int(rect.minY)) \(Int(rect.width))x\(Int(rect.height)))"
    }
}

enum DiagnosticReport {
    /// What "Copy Diagnostics" puts on the clipboard: the facts someone needs
    /// to look into a problem, and nothing about the windows themselves.
    static func text(config: Config, access: AccessStatus, hotkeyProblem: String?, configProblem: String?) -> String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        var lines = [
            "Snaply \(version)",
            "macOS \(ProcessInfo.processInfo.operatingSystemVersionString)",
            "Accessibility: \(access)",
            "macOS drag tiling on: \(SystemTiling.enabledTriggers.isEmpty ? "no" : SystemTiling.enabledTriggers.joined(separator: ", "))",
            "Enabled: \(config.enabled), trigger key: \(config.dragModifier.rawValue), require key: \(config.requireModifier), drop targets: \(config.dropTargets)",
            "Shortcuts: \(config.hotkeysEnabled ? "\(ModifierKey.symbols(for: config.hotkeyModifiers)), \(config.shortcuts.count) custom" : "off")\(hotkeyProblem.map { " (\($0))" } ?? "")",
            "Gap: \(Int(config.gap)), restore size: \(config.restoreSizeOnUnsnap), all displays: \(config.showOverlayOnAllDisplays)",
        ]
        if let configProblem { lines.append("Config problem: \(configProblem)") }
        lines.append("Displays (layouts per combination: \(config.layoutsPerDisplaySet)):")
        for screen in Screens.all() {
            let geometry = screen.geometry
            let layout = config.layout(forDisplay: geometry.id, aspectRatio: geometry.aspectRatio, connected: Screens.connectedIDs)
            let zones = Geometry.place(layout, on: geometry, gap: config.gap)
            lines.append(
                "  \(Log.describe(geometry.frame)) usable \(Log.describe(geometry.visibleFrame)), \(layout.zones.count) zones: "
                    + zones.map { "\($0.id)\(Log.describe($0.frame))" }.joined(separator: " "))
        }
        if config.diagnostics {
            // Not the full path: it holds the account name, and the report is meant to be pasted.
            lines.append("Log (~/Library/Logs/Snaply/\(Log.shared.url.lastPathComponent)):")
            lines.append(contentsOf: Log.shared.tail(200).map { "  " + $0 })
        } else {
            lines.append("Diagnostic log: off (Settings → Diagnostics)")
        }
        return lines.joined(separator: "\n") + "\n"
    }
}
