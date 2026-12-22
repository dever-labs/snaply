import AppKit
import ApplicationServices
import Carbon
import XCTest

@testable import SnaplyApp
import SnaplyCore

/// What Snaply assumes about macOS itself. When a macOS update changes one of
/// these, the failing test names the assumption that no longer holds.
final class PlatformContractTests: XCTestCase {
    override func setUpWithError() throws {
        try E2E.checkPreconditions()
    }

    func testWindowListStillReportsTheFieldsDragDetectionReads() throws {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        let list = try XCTUnwrap(CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]])
        let entry = try XCTUnwrap(list.first, "The window list is empty.")
        XCTAssertNotNil(entry[kCGWindowLayer as String] as? Int, "kCGWindowLayer")
        XCTAssertNotNil(entry[kCGWindowNumber as String] as? CGWindowID, "kCGWindowNumber")
        XCTAssertNotNil(entry[kCGWindowOwnerPID as String] as? pid_t, "kCGWindowOwnerPID")
        XCTAssertNotNil(entry[kCGWindowAlpha as String] as? Double, "kCGWindowAlpha")
        let bounds = try XCTUnwrap(entry[kCGWindowBounds as String] as? NSDictionary, "kCGWindowBounds")
        XCTAssertNotNil(CGRect(dictionaryRepresentation: bounds))
    }

    func testDisplaysHaveStableUUIDs() throws {
        let screens = Screens.all()
        XCTAssertFalse(screens.isEmpty, "No display.")
        for screen in screens {
            XCTAssertNotNil(UUID(uuidString: screen.geometry.id), "Display id is not a UUID: \(screen.geometry.id)")
            XCTAssertGreaterThan(screen.geometry.visibleFrame.width, 0)
            XCTAssertTrue(screen.geometry.frame.contains(screen.geometry.visibleFrame))
        }
        XCTAssertEqual(Screens.all().map(\.geometry.id), screens.map(\.geometry.id))
    }

    func testTilingPreferencesAreStillBooleans() {
        // Absent means on. Anything that is not a boolean means macOS changed how it stores these.
        for trigger in SystemTiling.triggers {
            let value = CFPreferencesCopyAppValue(trigger.key as CFString, "com.apple.WindowManager" as CFString)
            if let value { XCTAssertTrue(value is Bool, "\(trigger.key) is now \(type(of: value)): \(value)") }
        }
        XCTAssertLessThanOrEqual(SystemTiling.enabledTriggers.count, SystemTiling.triggers.count)
    }

    func testTurningOffSystemTilingIsReadBack() throws {
        // Changes a system preference, so only on a throwaway CI machine.
        try XCTSkipUnless(E2E.required, "Only where SNAPLY_E2E=required.")
        let domain = "com.apple.WindowManager" as CFString
        let before = SystemTiling.triggers.map { CFPreferencesCopyAppValue($0.key as CFString, domain) }
        defer {
            for (trigger, value) in zip(SystemTiling.triggers, before) {
                CFPreferencesSetAppValue(trigger.key as CFString, value, domain)
            }
            CFPreferencesAppSynchronize(domain)
        }
        SystemTiling.disable()
        XCTAssertFalse(SystemTiling.isEnabled)
        XCTAssertTrue(SystemTiling.enabledTriggers.isEmpty)
    }

    func testShortcutsRegisterAndArePressed() {
        // An unusual modifier set, so nothing else on the machine owns these keys.
        let modifiers: [ModifierKey] = [.control, .option, .command, .shift]
        let manager = HotkeyManager()
        var received: [SnapAction] = []
        manager.onAction = { received.append($0) }
        XCTAssertNil(manager.register(modifiers: modifiers), "Some shortcuts could not be registered.")
        defer { manager.unregisterAll() }

        let flags: CGEventFlags = [.maskControl, .maskAlternate, .maskCommand, .maskShift]
        Input.key(CGKeyCode(kVK_ANSI_3), down: true, flags: flags)
        Input.key(CGKeyCode(kVK_ANSI_3), down: false, flags: flags)
        XCTAssertTrue(E2E.wait(3) { !received.isEmpty }, "The shortcut was registered but pressing it did nothing.")
        XCTAssertEqual(received.first, .zone(3))

        received.removeAll()
        // A real arrow key always carries these two flags as well.
        let arrowFlags = flags.union([.maskSecondaryFn, .maskNumericPad])
        Input.key(CGKeyCode(kVK_RightArrow), down: true, flags: arrowFlags)
        Input.key(CGKeyCode(kVK_RightArrow), down: false, flags: arrowFlags)
        XCTAssertTrue(E2E.wait(3) { !received.isEmpty })
        XCTAssertEqual(received.first, .next)
    }

    func testCustomShortcutRegistersAndIsPressed() {
        var config = Config(hotkeyModifiers: [])  // no defaults: only the custom one
        let keys = Shortcut(keyCode: kVK_ANSI_L, modifiers: [.control, .option, .command, .shift])
        config.setShortcut(.some(keys), for: .zone(12))
        let manager = HotkeyManager()
        var received: [SnapAction] = []
        manager.onAction = { received.append($0) }
        XCTAssertNil(manager.register(config.resolvedShortcuts().bindings))
        defer { manager.unregisterAll() }

        let flags: CGEventFlags = [.maskControl, .maskAlternate, .maskCommand, .maskShift]
        Input.key(CGKeyCode(kVK_ANSI_L), down: true, flags: flags)
        Input.key(CGKeyCode(kVK_ANSI_L), down: false, flags: flags)
        XCTAssertTrue(E2E.wait(3) { !received.isEmpty }, "The custom shortcut was registered but pressing it did nothing.")
        XCTAssertEqual(received.first, .zone(12))
    }

    func testShortcutsRefuseModifiersThatWouldCaptureTyping() {
        let manager = HotkeyManager()
        XCTAssertNotNil(manager.register(modifiers: [.shift]))
        XCTAssertNotNil(manager.register(modifiers: []))
    }

    /// The check Snaply uses to notice access that is listed but no longer works.
    func testAccessProbeSucceedsWhenAccessIsGranted() throws {
        try E2E.checkPreconditions()
        XCTAssertTrue(Accessibility.probe(), "A harmless Accessibility call was refused although the process is trusted.")
        XCTAssertFalse(Accessibility.refused)
    }
}
