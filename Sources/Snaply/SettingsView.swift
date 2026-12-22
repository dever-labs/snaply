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
    /// Called when recording a shortcut starts and ends, so the registered
    /// shortcuts can step aside meanwhile.
    var onRecordingChange: ((Bool) -> Void)?

    /// The action whose shortcut is being recorded.
    @Published private(set) var recording: ShortcutAction?
    /// Says which action lost its keys to the shortcut just recorded.
    @Published var shortcutNotice: String?
    private var recorder: Any?

    /// Every action a shortcut can be given to, in the order Settings lists them.
    var shortcutActions: [ShortcutAction] {
        // 1…9 plus every zone number in use; not a range, a zone may be numbered 500.
        let zones = Set(1...9).union(config.layouts.flatMap(\.zones).map(\.id)).sorted()
        return zones.map { ShortcutAction.zone($0) }
            + [.next, .previous, .nextDisplay, .previousDisplay, .nextLayout]
            + config.layouts.map { .layout($0.id) }
    }

    func startRecording(_ action: ShortcutAction) {
        stopRecording()
        recording = action
        onRecordingChange?(true)
        recorder = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let action = self.recording else { return event }
            let keyCode = Int(event.keyCode)
            if keyCode == KeyCodes.escape {
                self.stopRecording()
                return nil
            }
            self.record(Shortcut(keyCode: keyCode, modifiers: SettingsModel.modifiers(in: event.modifierFlags)), for: action)
            return nil
        }
    }

    /// Takes a pressed key as the new shortcut; refuses one that would swallow typing.
    @discardableResult
    func record(_ shortcut: Shortcut, for action: ShortcutAction) -> Bool {
        guard shortcut.isUsable else {
            NSSound.beep()
            return false
        }
        stopRecording()
        var copy = config
        let previous = copy.takeShortcut(shortcut, for: action)
        shortcutNotice = previous.map {
            "\(shortcut.displayName) now belongs to \(ShortcutTitles.title(of: action, layouts: config.layouts)). "
                + "\(ShortcutTitles.title(of: $0, layouts: config.layouts)) no longer uses it."
        }
        onChange?(copy)
        return true
    }

    func stopRecording() {
        guard recording != nil || recorder != nil else { return }
        if let recorder { NSEvent.removeMonitor(recorder) }
        recorder = nil
        recording = nil
        onRecordingChange?(false)
    }

    /// A shortcut, `.some(nil)` for none, or nil to go back to the default.
    func setShortcut(_ shortcut: Shortcut??, for action: ShortcutAction) {
        shortcutNotice = nil
        var copy = config
        copy.setShortcut(shortcut, for: action)
        onChange?(copy)
    }

    static func modifiers(in flags: NSEvent.ModifierFlags) -> [ModifierKey] {
        var result: [ModifierKey] = []
        if flags.contains(.control) { result.append(.control) }
        if flags.contains(.option) { result.append(.option) }
        if flags.contains(.shift) { result.append(.shift) }
        if flags.contains(.command) { result.append(.command) }
        return result
    }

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

    @State private var showAllShortcuts = false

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
                }
                if model.config.hotkeysEnabled {
                    DisclosureGroup("All shortcuts", isExpanded: $showAllShortcuts) {
                        // Its own scroll area: the list grows with zones and layouts, the window must not.
                        ScrollView {
                            VStack(spacing: 6) {
                                ForEach(model.shortcutActions, id: \.self) { action in
                                    ShortcutRow(model: model, action: action)
                                }
                            }
                            .padding(.trailing, 12)
                        }
                        .frame(height: 230)
                        if let notice = model.shortcutNotice {
                            Label(notice, systemImage: "arrow.left.arrow.right")
                                .font(.callout)
                        }
                        Text("Record a shortcut for anything in the list, such as a zone above 9 or a layout. The modifiers above only set the defaults.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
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
                Toggle("Remember layouts per combination of displays", isOn: model.binding(\.layoutsPerDisplaySet))
                if model.config.layoutsPerDisplaySet {
                    Text("A layout you choose for a display is remembered for the displays connected at that moment. The laptop panel can then use one layout beside your desk monitor and another on its own. A combination you have not chosen for uses the display's first choice.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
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
        .onDisappear { model.stopRecording() }
        .frame(width: 500)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// One action with its shortcut, a button to record another and a menu to drop or reset it.
struct ShortcutRow: View {
    @ObservedObject var model: SettingsModel
    let action: ShortcutAction

    var body: some View {
        // What is really registered: a default whose keys went elsewhere shows as none.
        let shortcut = model.config.effectiveShortcut(for: action)
        let custom = model.config.customBinding(for: action) != nil
        HStack {
            Text(ShortcutTitles.title(of: action, layouts: model.config.layouts))
            Spacer()
            if model.recording == action {
                Text("Press the keys, or Esc")
                    .foregroundStyle(.secondary)
                Button("Cancel") { model.stopRecording() }
            } else {
                Text(shortcut?.displayName ?? "None")
                    .monospacedDigit()
                    .foregroundStyle(custom ? .primary : .secondary)
                Button("Record") { model.startRecording(action) }
                Menu {
                    Button("Use Default") { model.setShortcut(nil, for: action) }
                        .disabled(!custom)
                    Button("No Shortcut") { model.setShortcut(.some(nil), for: action) }
                        .disabled(shortcut == nil)
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
        }
    }
}
