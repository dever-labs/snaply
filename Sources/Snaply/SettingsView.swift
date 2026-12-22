import AppKit
import SnaplyCore
import SwiftUI

final class SettingsModel: ObservableObject {
    @Published var config = Config()
    @Published var launchAtLogin = false
    @Published var hotkeyProblem: String?
    @Published var configProblem: String?
    @Published var systemEdgeTilingOn = false

    /// Called with the edited config; the app delegate saves and applies it.
    var onChange: ((Config) -> Void)?
    var onLaunchAtLoginChange: ((Bool) -> Void)?
    var onDisableSystemTiling: (() -> Void)?

    func binding<Value>(_ keyPath: WritableKeyPath<Config, Value>) -> Binding<Value> {
        Binding(
            get: { self.config[keyPath: keyPath] },
            set: { newValue in
                var copy = self.config
                copy[keyPath: keyPath] = newValue
                self.onChange?(copy)
            })
    }

    func modifierBinding(_ key: ModifierKey) -> Binding<Bool> {
        Binding(
            get: { self.config.hotkeyModifiers.contains(key) },
            set: { isOn in
                var copy = self.config
                copy.hotkeyModifiers.removeAll { $0 == key }
                if isOn { copy.hotkeyModifiers.append(key) }
                self.onChange?(copy)
            })
    }
}

struct SettingsView: View {
    @ObservedObject var model: SettingsModel

    private var shortcutPrefix: String {
        ModifierKey.symbols(for: model.config.hotkeyModifiers)
    }

    var body: some View {
        Form {
            if let problem = model.configProblem {
                Section {
                    Label(problem, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text("Snaply keeps using the last good settings. Fix the file, or change a setting here: the unreadable file is then kept as config.invalid-….json next to it and replaced.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Drag to Snap") {
                Toggle("Enable Snaply", isOn: model.binding(\.enabled))
                Picker("Trigger key", selection: model.binding(\.dragModifier)) {
                    ForEach(ModifierKey.allCases) { key in
                        Text(key.displayName).tag(key)
                    }
                }
                Picker("Show zones", selection: model.binding(\.requireModifier)) {
                    Text("While the trigger key is held").tag(true)
                    Text("On every drag (trigger key hides them)").tag(false)
                }
                .disabled(model.config.dropTargets)
                Toggle("Snap without the trigger key, using drop targets", isOn: model.binding(\.dropTargets))
                if model.config.dropTargets {
                    Text("Every window drag shows a target in the middle of each zone. Drop the window on a target to snap it into that zone; drop it anywhere else to just move it. Holding the trigger key still shows the full zones.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Toggle("Show zones on all displays", isOn: model.binding(\.showOverlayOnAllDisplays))
                Toggle("Restore a window's size when it is dragged out of a zone", isOn: model.binding(\.restoreSizeOnUnsnap))
            }

            if model.systemEdgeTilingOn {
                Section("macOS Window Tiling") {
                    Label(
                        "macOS also tiles windows that are dragged to a screen edge or the menu bar, or dragged with ⌥ held. It shows its own preview and moves the window first, so the two compete.",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .foregroundStyle(.orange)
                    HStack {
                        Text("Turn the macOS drag tiling off to let Snaply handle drags alone. You can turn it on again in System Settings → Desktop & Dock.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Turn Off") { model.onDisableSystemTiling?() }
                    }
                }
            }

            Section("Keyboard Shortcuts") {
                Toggle("Enable shortcuts", isOn: model.binding(\.hotkeysEnabled))
                HStack {
                    Text("Modifiers")
                    Spacer()
                    ForEach([ModifierKey.control, .option, .shift, .command]) { key in
                        Toggle(key.symbol, isOn: model.modifierBinding(key))
                            .toggleStyle(.button)
                            .help(key.displayName)
                    }
                }
                .disabled(!model.config.hotkeysEnabled)
                if let problem = model.hotkeyProblem {
                    Label(problem, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                } else if model.config.hotkeysEnabled {
                    LabeledContent("Snap to zone", value: "\(shortcutPrefix)1 … \(shortcutPrefix)9")
                    LabeledContent("Next / previous zone", value: "\(shortcutPrefix)→  \(shortcutPrefix)←")
                }
            }

            Section("Layout") {
                LabeledContent("Gap between zones") {
                    HStack {
                        Slider(value: model.binding(\.gap), in: 0...32, step: 1)
                            .frame(width: 180)
                        Text("\(Int(model.config.gap)) pt")
                            .monospacedDigit()
                            .frame(width: 44, alignment: .trailing)
                    }
                }
                Text("Zones are edited per display from the Snaply menu bar icon.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Section("Diagnostics") {
                Toggle("Keep a diagnostic log", isOn: model.binding(\.diagnostics))
                HStack {
                    Text("Records what Snaply does (a drag was seen, a window went to zone 2) in a file on this Mac. No window titles, app names or text, and nothing is sent anywhere. **Copy Diagnostics** in the menu includes its last lines.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Show Log") { NSWorkspace.shared.activateFileViewerSelecting([Log.shared.url]) }
                        .disabled(!FileManager.default.fileExists(atPath: Log.shared.url.path))
                }
            }

            Section {
                Toggle(
                    "Launch at login",
                    isOn: Binding(
                        get: { model.launchAtLogin },
                        set: { model.onLaunchAtLoginChange?($0) }))
            }
        }
        .formStyle(.grouped)
        .frame(width: 500)
        .fixedSize(horizontal: false, vertical: true)
    }
}
