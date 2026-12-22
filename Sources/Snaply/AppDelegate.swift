import AppKit
import ServiceManagement
import SnaplyCore
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let store: ConfigStore
    private(set) var config = Config()

    /// - Parameter store: where the config is kept; tests pass a temporary file.
    init(store: ConfigStore = ConfigStore(url: ConfigStore.defaultURL)) {
        self.store = store
        super.init()
    }

    private var configProblem: String?

    private let engine = SnapEngine()
    private let overlay = OverlayController()
    private lazy var drag = DragSnapController(engine: engine, overlay: overlay)
    private let hotkeys = HotkeyManager()
    private var registeredShortcuts: [String]?
    private let settingsModel = SettingsModel()

    private var statusItem: NSStatusItem!
    private var settingsWindow: NSWindow?
    private var permissionWindow: NSWindow?
    private var editor: ZoneEditor?

    private var trusted = false
    private var access = AccessStatus.notGranted
    private var accessTicks = 0
    private var flashGeneration = 0
    private var trustTimer: Timer?
    private var watcher: ConfigWatcher?
    /// True while config.json on disk could not be read. The next save keeps a copy of it first.
    private var diskConfigUnreadable = false

    // MARK: Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        Accessibility.configureTimeout()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "rectangle.split.3x1", accessibilityDescription: "Snaply")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        hotkeys.onAction = { [weak self] in self?.perform($0) }
        settingsModel.onChange = { [weak self] in self?.apply($0, persist: true) }
        settingsModel.onRecordingChange = { [weak self] recording in
            guard let self else { return }
            // While a shortcut is being recorded, ours must not fire or swallow the keys.
            if recording {
                self.hotkeys.unregisterAll()
                self.registeredShortcuts = nil
            } else {
                self.registerShortcuts(for: self.config, force: true)
            }
        }
        settingsModel.onLaunchAtLoginChange = { [weak self] in self?.setLaunchAtLogin($0) }
        settingsModel.onDisableSystemTiling = { [weak self] in
            SystemTiling.disable()
            self?.settingsModel.systemEdgeTilingOn = SystemTiling.isEnabled
        }

        switch store.load() {
        case .missing(let fresh):
            apply(fresh, persist: true)  // write the defaults so there is a file to edit
        case .loaded(let loaded):
            apply(loaded, persist: false)
        case .invalid(let message):
            configProblem = "config.json: \(message)"
            diskConfigUnreadable = true
            apply(Config(), persist: false)
        }
        watchConfigFile()

        Accessibility.onRefused = { [weak self] in self?.checkAccess(probe: false) }
        if Accessibility.isTrusted { Accessibility.probe() }
        access = AccessStatus(listed: Accessibility.isTrusted, refused: Accessibility.refused)
        trusted = access == .granted
        trustChanged()
        if !trusted { showPermissionWindow() }
        trustTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            guard let self else { return }
            // A real call now and then, and on every tick while access is
            // refused, so that getting it back is noticed as well.
            self.accessTicks += 1
            self.checkAccess(probe: Accessibility.refused || self.accessTicks % 20 == 0)
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.checkAccess(probe: true) }

        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification,
            object: nil)
    }

    /// Opening the app again while it runs (Finder, Spotlight) shows Settings.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        trusted ? showSettings() : showPermissionWindow()
        return false
    }

    @objc private func screensChanged() {
        registerShortcuts(for: config)  // the display shortcuts come and go with a second display
        Log.write("displays changed: " + Screens.all().map { Log.describe($0.geometry.frame) }.joined(separator: " "))
        drag.cancel()
        overlay.reset()
        guard let editor else { return }

        // Never throw away zones the user is in the middle of drawing.
        let changed = editor.hasChanges
        let draft = editor.detach()
        let displayID = editor.displayID
        self.editor = nil
        if let screen = Screens.all().first(where: { $0.geometry.id == displayID }) {
            edit(draft, on: screen)  // same display, new size or arrangement: carry on
        } else if changed, !draft.zones.isEmpty {
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.messageText = "Save your changes to “\(draft.name)”?"
            alert.informativeText = "The display you were editing zones on was disconnected."
            alert.addButton(withTitle: "Save")
            alert.addButton(withTitle: "Discard")
            if alert.runModal() == .alertFirstButtonReturn { commit(draft.sanitized(), forDisplay: displayID) }
        }
    }

    private func commit(_ layout: Layout, forDisplay displayID: String) {
        var copy = config
        if let index = copy.layouts.firstIndex(where: { $0.id == layout.id }) {
            copy.layouts[index] = layout
        } else {
            copy.layouts.append(layout)
        }
        copy.assign(layout: layout.id, toDisplay: displayID, connected: Screens.connectedIDs)
        apply(copy, persist: true)
    }

    private func checkAccess(probe: Bool) {
        let listed = Accessibility.isTrusted
        if listed, probe { Accessibility.probe() }
        let now = AccessStatus(listed: listed, refused: Accessibility.refused)
        guard now != access else { return }
        Log.write("access \(access) -> \(now)")
        access = now
        trusted = now == .granted
        trustChanged()
        // Losing access while running would otherwise only grey out the icon.
        if now == .stale || permissionWindow != nil { showPermissionWindow() }
    }

    private func trustChanged() {
        if trusted {
            drag.start()
            permissionWindow?.close()
            permissionWindow = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.offerToDisableSystemTiling() }
        } else {
            drag.stop()
        }
        updateStatusIcon()
    }

    private func updateStatusIcon() {
        statusItem.button?.appearsDisabled = !trusted || !config.enabled
        statusItem.button?.toolTip =
            !trusted
            ? (access == .stale ? "Snaply — Accessibility access stopped working" : "Snaply — needs Accessibility access")
            : (config.enabled ? "Snaply" : "Snaply — paused")
    }

    // MARK: Config

    func apply(_ new: Config, persist: Bool) {
        let clean = new.sanitized()
        if clean.diagnostics != Log.shared.isEnabled {
            Log.shared.isEnabled = clean.diagnostics
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
            Log.write("logging on: Snaply \(version), macOS \(ProcessInfo.processInfo.operatingSystemVersionString), access \(access)")
        }
        config = clean
        engine.config = clean
        drag.config = clean
        if !clean.enabled { drag.cancel() }

        registerShortcuts(for: clean)

        if persist {
            do {
                if diskConfigUnreadable {
                    // Never overwrite a file we could not read without keeping it.
                    guard !FileManager.default.fileExists(atPath: store.url.path) || store.backUpCurrentFile() != nil else {
                        throw CocoaError(.fileWriteUnknown, userInfo: [
                            NSLocalizedDescriptionKey: "the unreadable config.json could not be backed up first"
                        ])
                    }
                    diskConfigUnreadable = false
                }
                try store.save(clean)
                configProblem = nil
            } catch {
                configProblem = "Could not save settings: \(error.localizedDescription)"
            }
        }
        settingsModel.config = clean
        settingsModel.configProblem = configProblem
        if statusItem != nil { updateStatusIcon() }
    }

    private func registerShortcuts(for config: Config, force: Bool = false) {
        var resolved = config.resolvedShortcuts()
        if NSScreen.screens.count < 2 {
            // With one display the default ⌃⌥↑ / ⌃⌥↓ would only take those keys
            // away from other apps. Shortcuts the user recorded stay.
            resolved.bindings.removeAll { binding in
                (binding.action == .nextDisplay || binding.action == .previousDisplay)
                    && config.customBinding(for: binding.action) == nil
            }
        }
        let wanted: [String]? =
            config.enabled && config.hotkeysEnabled
            ? resolved.bindings.map { "\($0.action.key)=\($0.shortcut.pressIdentity)" } : nil
        guard force || wanted != registeredShortcuts else { return }
        registeredShortcuts = wanted
        guard wanted != nil else {
            hotkeys.unregisterAll()
            settingsModel.hotkeyProblem = nil
            return
        }
        var problems: [String] = []
        if resolved.bindings.isEmpty { problems.append("Shortcuts are off: choose at least ⌃, ⌥ or ⌘.") }
        if let failed = hotkeys.register(resolved.bindings) { problems.append(failed) }
        if !resolved.conflicts.isEmpty {
            problems.append(
                "Same keys as another shortcut: " + resolved.conflicts.map { self.title(of: $0, in: config) }.joined(separator: ", "))
        }
        settingsModel.hotkeyProblem = problems.isEmpty ? nil : problems.joined(separator: " ")
        Log.write("shortcuts registered: \(resolved.bindings.count), \(settingsModel.hotkeyProblem ?? "all claimed")")
    }

    private func title(of action: ShortcutAction, in config: Config) -> String {
        ShortcutTitles.title(of: action, layouts: config.layouts)
    }

    /// Picks up edits made to config.json by hand.
    private func watchConfigFile() {
        let watcher = ConfigWatcher(url: store.url) { [weak self] in self?.reloadFromDisk() }
        watcher.start()
        self.watcher = watcher
    }

    private func reloadFromDisk() {
        switch store.load() {
        case .loaded(let loaded):
            diskConfigUnreadable = false
            guard loaded != config || configProblem != nil else { return }
            configProblem = nil
            apply(loaded, persist: false)
        case .invalid(let message):
            configProblem = "config.json: \(message)"
            diskConfigUnreadable = true
            settingsModel.configProblem = configProblem
        case .missing:
            break
        }
    }

    // MARK: Actions

    private func perform(_ action: SnapAction) {
        guard config.enabled else { return }
        switch action {
        case .nextLayout, .layout:
            let done = switchLayout(action)
            Log.write("shortcut \(action): \(done ? "done" : "nothing to do")")
            return
        default: break
        }
        guard trusted else { return showPermissionWindow() }
        let done = engine.perform(action)
        Log.write("shortcut \(action): \(done ? "done" : "nothing to do")")
    }

    /// Changes the layout of the display the user is working on: the one with
    /// the focused window, else the one under the pointer.
    @discardableResult
    private func switchLayout(_ action: ShortcutAction) -> Bool {
        let screens = Screens.all()
        let geometries = screens.map(\.geometry)
        let focused = trusted ? AXWindow.focused()?.frame : nil
        let geometry = focused.flatMap { Geometry.screen(for: $0, in: geometries) } ?? Geometry.screen(at: Screens.pointer, in: geometries)
        guard let geometry, let screen = screens.first(where: { $0.geometry.id == geometry.id }) else { return false }
        let current = config.layout(forDisplay: geometry.id, aspectRatio: geometry.aspectRatio, connected: Screens.connectedIDs)
        let wanted: Layout?
        switch action {
        case .layout(let id): wanted = config.layout(withID: id)
        default:
            let index = config.layouts.firstIndex { $0.id == current.id } ?? -1
            wanted = config.layouts.isEmpty ? nil : config.layouts[(index + 1) % config.layouts.count]
        }
        guard let wanted, wanted.id != current.id else {
            NSSound.beep()
            return false
        }
        setLayout(wanted.id, forDisplay: geometry.id)
        // Show the new zones for a moment: nothing else on screen says the layout changed.
        flashGeneration += 1
        let generation = flashGeneration
        overlay.show([(screen, engine.placedZones(on: geometry))], activeScreenID: nil, highlighted: [])
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
            guard let self, self.flashGeneration == generation, !self.drag.isShowingZones else { return }
            self.overlay.hide()
        }
        return true
    }

    private func copyDiagnostics() {
        let report = DiagnosticReport.text(
            config: config, access: access, hotkeyProblem: settingsModel.hotkeyProblem, configProblem: configProblem)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report, forType: .string)
    }

    private func setLayout(_ layoutID: String, forDisplay displayID: String) {
        var copy = config
        copy.assign(layout: layoutID, toDisplay: displayID, connected: Screens.connectedIDs)
        apply(copy, persist: true)
    }

    private func edit(_ layout: Layout, on screen: ResolvedScreen) {
        editor?.close()
        drag.cancel()
        let editor = ZoneEditor(screen: screen, layout: layout) { [weak self] result in
            guard let self else { return }
            self.editor = nil
            guard let result else { return }
            self.commit(result, forDisplay: screen.geometry.id)
        }
        self.editor = editor
        editor.show()
    }

    private func deleteLayout(_ layout: Layout) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Delete the layout “\(layout.name)”?"
        alert.informativeText = "Displays using it go back to a default layout."
        alert.addButton(withTitle: "Delete")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        var copy = config
        copy.layouts.removeAll { $0.id == layout.id }
        apply(copy, persist: true)
    }

    private static let tilingPromptAnsweredKey = "systemTilingPromptAnswered"

    /// Asked once: macOS' own drag tiling and Snaply react to the same drags.
    private func offerToDisableSystemTiling() {
        let defaults = UserDefaults.standard
        guard trusted, !defaults.bool(forKey: AppDelegate.tilingPromptAnsweredKey) else { return }
        let active = SystemTiling.enabledTriggers
        guard !active.isEmpty else { return }

        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Turn off macOS window tiling?"
        alert.informativeText =
            "macOS has its own tiling that reacts to the same window drags as Snaply. With both on, the window "
            + "first jumps to where macOS wants it and you see two previews at once.\n\nThese options in "
            + "System Settings → Desktop & Dock are on and would be switched off:\n\n"
            + active.map { "•  " + $0 }.joined(separator: "\n")
            + "\n\nKeyboard tiling and the green window button keep working. You can switch them back on there at any time."
        alert.addButton(withTitle: "Turn Off")
        alert.addButton(withTitle: "Keep Both")
        let response = alert.runModal()
        defaults.set(true, forKey: AppDelegate.tilingPromptAnsweredKey)
        if response == .alertFirstButtonReturn {
            SystemTiling.disable()
            settingsModel.systemEdgeTilingOn = SystemTiling.isEnabled
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            let alert = NSAlert()
            alert.messageText = "Could not change Launch at Login"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
        settingsModel.launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    // MARK: Windows

    private func showSettings() {
        settingsModel.launchAtLogin = SMAppService.mainApp.status == .enabled
        settingsModel.systemEdgeTilingOn = SystemTiling.isEnabled
        if settingsWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: settingsModel)))
            window.title = "Snaply Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            // Recording a shortcut pauses all of them and takes every key press:
            // it must not outlive the window it was started in.
            for name in [NSWindow.willCloseNotification, NSWindow.didResignKeyNotification] {
                NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                    self?.settingsModel.stopRecording()
                }
            }
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    private func showPermissionWindow() {
        let view = PermissionView(
            stale: access == .stale,
            openSettings: PermissionActions.openSettings,
            resetPermission: PermissionActions.resetEntry,
            restart: PermissionActions.restart,
            quit: { NSApp.terminate(nil) })
        if let window = permissionWindow {
            window.contentViewController = NSHostingController(rootView: view)
        } else {
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.title = "Snaply"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            permissionWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        permissionWindow?.makeKeyAndOrderFront(nil)
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        if !trusted {
            menu.addItem(ActionItem("Grant Accessibility Access…") { [weak self] in self?.showPermissionWindow() })
            menu.addItem(.separator())
        }
        if configProblem != nil {
            menu.addItem(ActionItem("⚠︎ Problem with config.json…") { [weak self] in self?.showSettings() })
            menu.addItem(.separator())
        }
        if trusted, SystemTiling.isEnabled {
            menu.addItem(ActionItem("⚠︎ macOS tiling is on and competes with Snaply…") { [weak self] in self?.showSettings() })
            menu.addItem(.separator())
        }

        menu.addItem(
            ActionItem("Enabled", checked: config.enabled) { [weak self] in
                guard let self else { return }
                var copy = self.config
                copy.enabled.toggle()
                self.apply(copy, persist: true)
            })
        menu.addItem(.separator())

        let screens = Screens.all()
        for screen in screens {
            if screens.count == 1 {
                menu.addItem(header("Layout"))
                layoutItems(for: screen).forEach(menu.addItem)
            } else {
                let item = NSMenuItem(title: screen.geometry.name, action: nil, keyEquivalent: "")
                let submenu = NSMenu()
                layoutItems(for: screen).forEach(submenu.addItem)
                item.submenu = submenu
                menu.addItem(item)
            }
        }
        if config.layouts.count > 1 {
            menu.addItem(menuItem(for: .nextLayout))
            let item = NSMenuItem(title: "Delete Layout", action: nil, keyEquivalent: "")
            let submenu = NSMenu()
            for layout in config.layouts {
                submenu.addItem(ActionItem(layout.name) { [weak self] in self?.deleteLayout(layout) })
            }
            item.submenu = submenu
            menu.addItem(item)
        }
        menu.addItem(.separator())

        let snap = NSMenuItem(title: "Snap Focused Window", action: nil, keyEquivalent: "")
        let snapMenu = NSMenu()
        let zoneCount = screens.map { engine.placedZones(on: $0.geometry).map(\.id).max() ?? 0 }.max() ?? 0
        var actions: [ShortcutAction?] = (1...max(zoneCount, 1)).map { .zone($0) }
        actions += [nil, .next, .previous]
        if screens.count > 1 { actions += [nil, .nextDisplay, .previousDisplay] }
        actions += [nil, .nextDesktop, .previousDesktop]
        for action in actions {
            guard let action else {
                snapMenu.addItem(.separator())
                continue
            }
            snapMenu.addItem(menuItem(for: action))
        }
        snap.submenu = snapMenu
        snap.isEnabled = trusted && config.enabled
        menu.addItem(snap)
        menu.addItem(.separator())

        let settings = ActionItem("Settings…") { [weak self] in self?.showSettings() }
        settings.keyEquivalent = ","
        menu.addItem(settings)
        menu.addItem(
            ActionItem("Reveal Config File") { [weak self] in
                guard let self else { return }
                NSWorkspace.shared.activateFileViewerSelecting([self.store.url])
            })
        menu.addItem(ActionItem("Copy Diagnostics") { [weak self] in self?.copyDiagnostics() })
        menu.addItem(.separator())

        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        menu.addItem(header("Snaply \(version ?? "dev")"))
        let quit = ActionItem("Quit Snaply") { NSApp.terminate(nil) }
        quit.keyEquivalent = "q"
        menu.addItem(quit)
    }

    private func layoutItems(for screen: ResolvedScreen) -> [NSMenuItem] {
        let displayID = screen.geometry.id
        let current = config.layout(
            forDisplay: displayID, aspectRatio: screen.geometry.aspectRatio, connected: Screens.connectedIDs)
        var items: [NSMenuItem] = config.layouts.map { layout in
            ActionItem(layout.name, checked: layout.id == current.id) { [weak self] in
                self?.setLayout(layout.id, forDisplay: displayID)
            }
        }
        items.append(.separator())
        items.append(ActionItem("Edit “\(current.name)”…") { [weak self] in self?.edit(current, on: screen) })
        items.append(
            ActionItem("New Layout…") { [weak self] in
                self?.edit(Layout(name: "Custom Layout", zones: current.zones), on: screen)
            })
        return items
    }

    /// A menu item for an action, showing its shortcut when it has one.
    private func menuItem(for action: ShortcutAction) -> NSMenuItem {
        let item = ActionItem(title(of: action, in: config)) { [weak self] in self?.perform(action) }
        if let registered = registeredShortcuts, let shortcut = config.shortcut(for: action),
            registered.contains("\(action.key)=\(shortcut.pressIdentity)"),
            let key = ShortcutTitles.keyEquivalent(for: shortcut.keyCode)
        {
            item.keyEquivalent = key
            item.keyEquivalentModifierMask = modifierMask(shortcut.modifiers)
        }
        return item
    }

    private func header(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    private func modifierMask(_ keys: [ModifierKey]) -> NSEvent.ModifierFlags {
        var mask: NSEvent.ModifierFlags = []
        for key in keys {
            switch key {
            case .shift: mask.insert(.shift)
            case .control: mask.insert(.control)
            case .option: mask.insert(.option)
            case .command: mask.insert(.command)
            }
        }
        return mask
    }
}

/// A menu item that runs a closure.
final class ActionItem: NSMenuItem {
    private let handler: () -> Void

    init(_ title: String, checked: Bool = false, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
        state = checked ? .on : .off
    }

    required init(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func fire() { handler() }
}
