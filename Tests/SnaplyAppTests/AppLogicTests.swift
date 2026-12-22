import AppKit
import Carbon.HIToolbox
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
}
