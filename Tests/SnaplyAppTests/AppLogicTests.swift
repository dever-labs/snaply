import AppKit
import Carbon.HIToolbox
import SwiftUI
import XCTest

@testable import SnaplyApp
import SnaplyCore

/// App code that needs no other window and no Accessibility access.
final class AppLogicTests: XCTestCase {
    // MARK: Settings: shortcuts

    func testSettingsListEveryActionThatCanHaveAShortcut() {
        let model = SettingsModel()
        var config = Config()
        config.layouts = [
            Layout(id: "a", name: "A", zones: (1...11).map { Zone(id: $0, x: 0, y: 0, width: 0.05, height: 1) }),
            Layout(id: "b", name: "B", zones: [Zone(id: 1, x: 0, y: 0, width: 1, height: 1), Zone(id: 500, x: 0, y: 0, width: 1, height: 1)]),
        ]
        model.config = config
        let actions = model.shortcutActions
        XCTAssertEqual(actions.prefix(12), ((1...11).map { ShortcutAction.zone($0) } + [.zone(500)])[...])
        XCTAssertEqual(actions.count, 12 + 7, "A zone numbered 500 must not add 500 rows.")
        XCTAssertEqual(actions.suffix(7), [.next, .previous, .nextDisplay, .previousDisplay, .nextLayout, .layout("a"), .layout("b")])
        XCTAssertEqual(ShortcutTitles.title(of: .layout("b"), layouts: config.layouts), "Layout “B”")
    }

    func testRecordingAShortcutChangesTheConfigAndPausesTheOthers() {
        let model = SettingsModel()
        var saved: [Config] = []
        var pauses: [Bool] = []
        model.onChange = { saved.append($0); model.config = $0 }
        model.onRecordingChange = { pauses.append($0) }

        model.startRecording(.zone(10))
        XCTAssertEqual(model.recording, .zone(10))
        XCTAssertEqual(pauses, [true])
        // Shift alone would swallow typing: refused, still recording.
        XCTAssertFalse(model.record(Shortcut(keyCode: 0, modifiers: [.shift]), for: .zone(10)))
        XCTAssertEqual(model.recording, .zone(10))
        XCTAssertTrue(saved.isEmpty)

        let keys = Shortcut(keyCode: 29, modifiers: [.control, .option])
        XCTAssertTrue(model.record(keys, for: .zone(10)))
        XCTAssertNil(model.recording)
        XCTAssertEqual(pauses, [true, false])
        XCTAssertEqual(saved.last?.shortcut(for: .zone(10)), keys)

        model.setShortcut(.some(nil), for: .next)
        XCTAssertNil(saved.last?.shortcut(for: .next))
        model.setShortcut(nil, for: .next)
        XCTAssertEqual(saved.last?.shortcut(for: .next)?.keyCode, KeyCodes.rightArrow)
    }

    func testRecordingKeysInUseSaysWhoLostThem() {
        let model = SettingsModel()
        model.onChange = { model.config = $0 }
        model.startRecording(.nextLayout)
        XCTAssertTrue(model.record(Shortcut(keyCode: 18, modifiers: [.control, .option]), for: .nextLayout))
        XCTAssertEqual(model.shortcutNotice, "⌃⌥1 now belongs to Next Layout. Zone 1 no longer uses it.")
        XCTAssertNil(model.config.effectiveShortcut(for: .zone(1)))
        // Keys nobody uses: nothing to report.
        model.startRecording(.zone(10))
        XCTAssertTrue(model.record(Shortcut(keyCode: 0, modifiers: [.control, .option]), for: .zone(10)))
        XCTAssertNil(model.shortcutNotice)
    }

    func testModifiersAreReadFromAKeyPress() {
        XCTAssertEqual(SettingsModel.modifiers(in: [.command, .shift, .capsLock]), [.shift, .command])
        XCTAssertEqual(SettingsModel.modifiers(in: [.control, .option]), [.control, .option])
    }

    func testSettingsBindingsSendTheChangedConfig() {
        let model = SettingsModel()
        var saved: Config?
        model.onChange = { saved = $0 }
        model.binding(\.dropTargets).wrappedValue = true
        XCTAssertEqual(saved?.dropTargets, true)
        model.modifierBinding(.command).wrappedValue = true
        XCTAssertEqual(saved?.hotkeyModifiers, [.control, .option, .command])
        model.modifierBinding(.control).wrappedValue = false
        XCTAssertEqual(saved?.hotkeyModifiers, [.option])
    }

    // MARK: Key names

    func testKeyCodesMatchTheSystemOnes() {
        XCTAssertEqual(KeyCodes.digits[1], kVK_ANSI_1)
        XCTAssertEqual(KeyCodes.digits[5], kVK_ANSI_5)
        XCTAssertEqual(KeyCodes.digits[0], kVK_ANSI_0)
        XCTAssertEqual(KeyCodes.leftArrow, kVK_LeftArrow)
        XCTAssertEqual(KeyCodes.rightArrow, kVK_RightArrow)
        XCTAssertEqual(KeyCodes.upArrow, kVK_UpArrow)
        XCTAssertEqual(KeyCodes.downArrow, kVK_DownArrow)
        XCTAssertEqual(KeyCodes.escape, kVK_Escape)
        XCTAssertEqual(KeyCodes.name(of: kVK_ANSI_L), "L")
        XCTAssertEqual(KeyCodes.name(of: kVK_F1), "F1")
        XCTAssertTrue(KeyCodes.functionKeys.contains(kVK_F12))
        XCTAssertEqual(ShortcutTitles.keyEquivalent(for: kVK_ANSI_L), "l")
        XCTAssertNil(ShortcutTitles.keyEquivalent(for: kVK_F1))
    }

    // MARK: Zone editor

    /// A canvas for a 1000 × 800 display with nothing reserved, so view points are easy to read.
    private func canvas(_ zones: [Zone] = []) -> EditorCanvas {
        let area = CGRect(x: 0, y: 0, width: 1000, height: 800)
        return EditorCanvas(frame: area, area: area, zones: zones)
    }

    private var halves: [Zone] {
        [Zone(id: 1, x: 0, y: 0, width: 0.5, height: 1), Zone(id: 2, x: 0.5, y: 0, width: 0.5, height: 1)]
    }

    private func drag(_ canvas: EditorCanvas, from start: CGPoint, to end: CGPoint) {
        canvas.press(at: start)
        for step in 1...10 {
            let t = CGFloat(step) / 10
            canvas.drag(to: CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t))
        }
        canvas.release()
    }

    func testDraggingOnEmptySpaceDrawsAZone() {
        let canvas = canvas()
        drag(canvas, from: CGPoint(x: 100, y: 80), to: CGPoint(x: 400, y: 480))
        XCTAssertEqual(canvas.zones.count, 1)
        let zone = canvas.zones[0]
        XCTAssertEqual(zone.id, 1)
        XCTAssertEqual(zone.x, 0.1, accuracy: 0.011)
        XCTAssertEqual(zone.width, 0.3, accuracy: 0.03)
        XCTAssertEqual(zone.height, 0.5, accuracy: 0.03)
        XCTAssertEqual(canvas.selectedID, 1, "A new zone is selected.")
        // Too small to be a zone: nothing is added.
        drag(canvas, from: CGPoint(x: 700, y: 700), to: CGPoint(x: 705, y: 705))
        XCTAssertEqual(canvas.zones.count, 1)
    }

    func testDraggingASharedEdgeResizesBothZones() {
        let canvas = canvas(halves)
        drag(canvas, from: CGPoint(x: 497, y: 400), to: CGPoint(x: 617, y: 400))
        XCTAssertEqual(canvas.zones[0].width, 0.617, accuracy: 0.02)
        XCTAssertEqual(canvas.zones[1].x, canvas.zones[0].width, accuracy: 1e-9)
        XCTAssertEqual(canvas.zones[0].width + canvas.zones[1].width, 1, accuracy: 1e-9)
    }

    func testDraggingAZoneOntoAnotherSwapsThem() {
        let canvas = canvas(halves)
        drag(canvas, from: CGPoint(x: 250, y: 400), to: CGPoint(x: 750, y: 400))
        XCTAssertEqual(canvas.zones.first { $0.id == 1 }?.x, 0.5)
        XCTAssertEqual(canvas.zones.first { $0.id == 2 }?.x, 0)
    }

    func testEveryEditIsOneUndoStep() {
        let canvas = canvas(halves)
        XCTAssertFalse(canvas.canUndo)
        canvas.select(1)
        canvas.splitSelected(vertically: false)
        XCTAssertEqual(canvas.zones.count, 3)
        drag(canvas, from: CGPoint(x: 497, y: 200), to: CGPoint(x: 600, y: 200))
        let afterDrag = canvas.zones
        canvas.select(2)
        canvas.deleteSelected()
        XCTAssertEqual(canvas.zones.count, 2)

        canvas.undo()
        XCTAssertEqual(canvas.zones, afterDrag, "Undo brings the deleted zone back.")
        canvas.undo()
        XCTAssertEqual(canvas.zones.first { $0.id == 1 }?.width, 0.5, "A whole drag is one step.")
        canvas.undo()
        XCTAssertEqual(canvas.zones, halves)
        XCTAssertFalse(canvas.canUndo)
        canvas.redo()
        canvas.redo()
        XCTAssertEqual(canvas.zones, afterDrag)
        // A click that changes nothing is not a step.
        canvas.press(at: CGPoint(x: 800, y: 400))
        canvas.release()
        canvas.undo()
        XCTAssertEqual(canvas.zones.first { $0.id == 1 }?.width, 0.5)
    }

    func testNumbersCanBeTypedForTheSelectedZone() {
        let canvas = canvas(halves)
        XCTAssertNil(canvas.selectedPoints)
        canvas.select(1)
        XCTAssertEqual(canvas.selectedPoints, [.x: 0, .y: 0, .width: 500, .height: 800])
        canvas.setSelected(.width, points: 620)
        XCTAssertEqual(canvas.selectedPoints?[.width], 620)
        XCTAssertEqual(canvas.zones[1].x, 0.62, accuracy: 1e-9)
        XCTAssertEqual(canvas.zones[1].width, 0.38, accuracy: 1e-9)
        canvas.undo()
        XCTAssertEqual(canvas.zones, halves)
    }

    func testALockedZoneKeepsItsLockAtTheTypedSize() {
        let canvas = canvas(halves)
        canvas.select(1)
        canvas.toggleFixedWidthOfSelected()
        XCTAssertEqual(canvas.zones[0].fixedWidth, 500)
        canvas.setSelected(.width, points: 640)
        XCTAssertEqual(canvas.zones[0].fixedWidth, 640)
        canvas.toggleFixedHeightOfSelected()
        XCTAssertEqual(canvas.zones[0].fixedHeight, 800)
        canvas.toggleFixedHeightOfSelected()
        XCTAssertNil(canvas.zones[0].fixedHeight)
    }

    func testTheEditorReportsChangesToItsPanel() {
        let canvas = canvas(halves)
        var changes = 0
        canvas.onChange = { changes += 1 }
        canvas.select(2)
        XCTAssertGreaterThan(changes, 0, "Selecting a zone must refresh the number fields.")
        changes = 0
        canvas.setSelected(.width, points: 300)
        XCTAssertGreaterThan(changes, 0)
    }

    // MARK: Menu

    /// An app delegate that was never launched: no status item, no monitors,
    /// and a config file of its own.
    private func app(_ change: (inout Config) -> Void = { _ in }) -> (AppDelegate, ConfigStore) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("snaply-menu-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let store = ConfigStore(url: folder.appendingPathComponent("config.json"))
        let delegate = AppDelegate(store: store)
        var config = Config()
        config.hotkeysEnabled = false  // the menu tests must not claim real shortcuts
        change(&config)
        delegate.apply(config, persist: false)
        return (delegate, store)
    }

    private func menu(of delegate: AppDelegate) -> NSMenu {
        let menu = NSMenu()
        delegate.menuNeedsUpdate(menu)
        return menu
    }

    private func allItems(_ menu: NSMenu) -> [NSMenuItem] {
        menu.items.flatMap { [$0] + ($0.submenu.map(allItems) ?? []) }
    }

    private func item(_ title: String, in menu: NSMenu) -> NSMenuItem? {
        allItems(menu).first { $0.title == title }
    }

    private func click(_ item: NSMenuItem?, file: StaticString = #filePath, line: UInt = #line) {
        guard let item, let action = item.action, let target = item.target else {
            return XCTFail("The menu item is missing or does nothing.", file: file, line: line)
        }
        _ = target.perform(action)
    }

    func testMenuHasEverythingAUserNeeds() throws {
        let (delegate, _) = app()
        let menu = menu(of: delegate)
        for title in ["Enabled", "Snap Focused Window", "Settings…", "Reveal Config File", "Copy Diagnostics", "Quit Snaply", "Next Layout", "Delete Layout"] {
            XCTAssertNotNil(item(title, in: menu), "“\(title)” is missing from the menu.")
        }
        // Not launched, so access was never checked: the way to grant it comes first.
        XCTAssertEqual(menu.items.first?.title, "Grant Accessibility Access…")
        XCTAssertEqual(item("Snap Focused Window", in: menu)?.isEnabled, false)
        XCTAssertEqual(item("Enabled", in: menu)?.state, .on)
        // Every layout can be picked and edited on every display.
        for layout in delegate.config.layouts {
            XCTAssertEqual(
                allItems(menu).filter { $0.title == layout.name }.count, NSScreen.screens.count + 1,
                "“\(layout.name)” should be listed once per display and once under Delete Layout.")
        }
        XCTAssertNotNil(item("New Layout…", in: menu))
        XCTAssertFalse(allItems(menu).contains { $0.keyEquivalentModifierMask.contains(.control) }, "Shortcuts are off, yet the menu shows some.")
    }

    func testMenuListsOneSnapItemPerZoneAndTheMoves() throws {
        let screens = Screens.all()
        try XCTSkipIf(screens.isEmpty, "No display.")
        let (delegate, _) = app { config in
            config.layouts.append(Layout(id: "five", name: "Five", zones: (1...5).map { Zone(id: $0, x: Double($0 - 1) * 0.2, y: 0, width: 0.2, height: 1) }))
            for screen in screens { config.displayLayouts[screen.geometry.id] = "five" }
        }
        let snap = try XCTUnwrap(item("Snap Focused Window", in: menu(of: delegate))?.submenu)
        let titles = snap.items.filter { !$0.isSeparatorItem }.map(\.title)
        XCTAssertEqual(Array(titles.prefix(7)), ["Zone 1", "Zone 2", "Zone 3", "Zone 4", "Zone 5", "Next Zone", "Previous Zone"])
        XCTAssertEqual(titles.contains("Next Display"), screens.count > 1, "Moving between displays is only offered with more than one.")
    }

    func testTurningSnaplyOffFromTheMenuIsSaved() throws {
        let (delegate, store) = app()
        click(item("Enabled", in: menu(of: delegate)))
        XCTAssertFalse(delegate.config.enabled)
        XCTAssertEqual(item("Enabled", in: menu(of: delegate))?.state, .off)
        guard case .loaded(let saved) = store.load() else { return XCTFail("Nothing was saved.") }
        XCTAssertFalse(saved.enabled)
    }

    func testPickingALayoutFromTheMenuAssignsItToThatDisplay() throws {
        let screen = try XCTUnwrap(Screens.all().first, "No display.")
        let (delegate, store) = app()
        let wanted = try XCTUnwrap(delegate.config.layouts.last)
        let before = menu(of: delegate)
        // The first item with this name belongs to the first display.
        click(allItems(before).first { $0.title == wanted.name })
        XCTAssertEqual(delegate.config.displayLayouts[screen.geometry.id], wanted.id)
        XCTAssertEqual(allItems(menu(of: delegate)).first { $0.title == wanted.name }?.state, .on)
        XCTAssertNotNil(item("Edit “\(wanted.name)”…", in: menu(of: delegate)))
        guard case .loaded(let saved) = store.load() else { return XCTFail("Nothing was saved.") }
        XCTAssertEqual(saved.displayLayouts[screen.geometry.id], wanted.id)
    }

    func testNextLayoutFromTheMenuCyclesTheDisplayUnderThePointer() throws {
        let screens = Screens.all()
        let geometry = try XCTUnwrap(Geometry.screen(at: Screens.pointer, in: screens.map(\.geometry)), "No display.")
        let (delegate, _) = app()
        let layouts = delegate.config.layouts
        let current = delegate.config.layout(forDisplay: geometry.id, aspectRatio: geometry.aspectRatio)
        let index = try XCTUnwrap(layouts.firstIndex { $0.id == current.id })
        click(item("Next Layout", in: menu(of: delegate)))
        XCTAssertEqual(delegate.config.displayLayouts[geometry.id], layouts[(index + 1) % layouts.count].id)
        E2E.pump(1.2)  // let the brief preview of the new zones go away
    }

    func testCopyDiagnosticsPutsAReportOnTheClipboardWithoutPrivateData() throws {
        let (delegate, _) = app()
        let pasteboard = NSPasteboard.general
        let previous = pasteboard.string(forType: .string)
        defer {
            pasteboard.clearContents()
            if let previous { pasteboard.setString(previous, forType: .string) }
        }
        click(item("Copy Diagnostics", in: menu(of: delegate)))
        let report = try XCTUnwrap(pasteboard.string(forType: .string))
        XCTAssertTrue(report.hasPrefix("Snaply "))
        XCTAssertTrue(report.contains("Accessibility: notGranted"))
        XCTAssertTrue(report.contains("Displays"))
        XCTAssertTrue(report.contains("Diagnostic log: off"))
        XCTAssertFalse(report.contains(NSUserName()), "The report must not carry the user's name or home folder.")
    }

    // MARK: Windows

    func testSettingsAndPermissionWindowsLayOut() {
        let model = SettingsModel()
        model.config = Config(dropTargets: true, diagnostics: true, layoutsPerDisplaySet: true)
        model.hotkeyProblem = "In use by another app: ⌃⌥1"
        model.configProblem = "config.json: broken"
        model.systemEdgeTilingOn = true
        let settings = NSHostingView(rootView: SettingsView(model: model))
        XCTAssertGreaterThan(settings.fittingSize.height, 300)
        XCTAssertEqual(settings.fittingSize.width, 500, accuracy: 1)
        for stale in [false, true] {
            let permission = NSHostingView(
                rootView: PermissionView(stale: stale, openSettings: {}, resetPermission: {}, restart: {}, quit: {}))
            XCTAssertGreaterThan(permission.fittingSize.height, 150)
        }
    }

    // MARK: The overlay and desktops

    func testOverlayWindowsAreRebuiltWhenTheDesktopChanges() throws {
        let screen = try XCTUnwrap(Screens.all().first, "No display.")
        let zones = Geometry.place(Config().layouts[0], on: screen.geometry, gap: 8)
        let overlay = OverlayController()
        defer { overlay.reset() }

        // Nothing showing: the kept windows are dropped, nothing appears.
        overlay.show([(screen, zones)], activeScreenID: screen.geometry.id, highlighted: [1])
        overlay.hide()
        XCTAssertEqual(overlay.windowCount, 1, "The window is kept between drags.")
        overlay.activeSpaceChanged()
        XCTAssertEqual(overlay.windowCount, 0)
        XCTAssertFalse(overlay.isVisible)

        // Showing zones, as when a window is carried to another desktop: drawn again at once.
        overlay.show([(screen, zones)], activeScreenID: screen.geometry.id, highlighted: [1])
        overlay.activeSpaceChanged()
        XCTAssertTrue(overlay.isVisible)
        XCTAssertEqual(overlay.windowCount, 1)

        // The system's notification reaches it.
        overlay.hide()
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        XCTAssertEqual(overlay.windowCount, 0)
    }
}
