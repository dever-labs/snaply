import SnaplyCore
import SwiftUI

final class SettingsModel: ObservableObject {
    @Published var config = Config()
    @Published var launchAtLogin = false
    @Published var hotkeyProblem: String?
    @Published var configProblem: String?

    /// Called with the edited config; the app delegate saves and applies it.
    var onChange: ((Config) -> Void)?
    var onLaunchAtLoginChange: ((Bool) -> Void)?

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
                    Text("Snaply keeps using the last good settings. Fix the file, or change a setting here to overwrite it.")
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
                Toggle("Show zones on all displays", isOn: model.binding(\.showOverlayOnAllDisplays))
                Toggle("Restore a window's size when it is dragged out of a zone", isOn: model.binding(\.restoreSizeOnUnsnap))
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
