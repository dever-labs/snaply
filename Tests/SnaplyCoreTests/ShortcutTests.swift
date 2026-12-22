import CoreGraphics
import XCTest

@testable import SnaplyCore

final class ShortcutTests: XCTestCase {
    private let defaults: [ModifierKey] = [.control, .option]

    // MARK: Actions

    func testActionsSurviveTheirConfigSpelling() {
        let actions: [ShortcutAction] = [
            .zone(1), .zone(12), .next, .previous, .nextDisplay, .previousDisplay, .nextDesktop, .previousDesktop, .nextLayout, .layout("my-layout"),
            .layout("a:b"),
        ]
        for action in actions {
            XCTAssertEqual(ShortcutAction(key: action.key), action, action.key)
        }
        for bad in ["", "zone:", "zone:0", "zone:x", "layout:", "bogus", "Next"] {
            XCTAssertNil(ShortcutAction(key: bad), bad)
        }
    }

    // MARK: Defaults

    func testDefaultsAreDigitsAndArrowsWithTheModifierSet() {
        let config = Config()
        XCTAssertEqual(config.defaultShortcuts.count, 13)
        XCTAssertEqual(config.shortcut(for: .zone(3)), Shortcut(keyCode: 20, modifiers: defaults))
        XCTAssertEqual(config.shortcut(for: .next)?.keyCode, KeyCodes.rightArrow)
        XCTAssertEqual(config.shortcut(for: .previous)?.keyCode, KeyCodes.leftArrow)
        XCTAssertEqual(config.shortcut(for: .nextDisplay)?.keyCode, KeyCodes.downArrow)
        XCTAssertEqual(config.shortcut(for: .previousDisplay)?.keyCode, KeyCodes.upArrow)
        XCTAssertNil(config.shortcut(for: .zone(10)), "Zones above 9 have no default.")
        XCTAssertNil(config.shortcut(for: .nextLayout))
        XCTAssertNil(config.shortcut(for: .nextDesktop), "The experimental desktop move has no default keys.")
        XCTAssertEqual(config.shortcut(for: .zone(3))?.displayName, "⌃⌥3")
    }

    func testNoDefaultsWithModifiersThatWouldSwallowTyping() {
        XCTAssertTrue(Config(hotkeyModifiers: [.shift]).defaultShortcuts.isEmpty)
        XCTAssertTrue(Config(hotkeyModifiers: []).resolvedShortcuts().bindings.isEmpty)
    }

    // MARK: Custom shortcuts

    func testCustomShortcutReplacesTheDefaultAndCanBeReset() {
        var config = Config()
        let custom = Shortcut(keyCode: 0, modifiers: [.command, .option])
        config.setShortcut(.some(custom), for: .zone(2))
        XCTAssertEqual(config.shortcut(for: .zone(2)), custom)
        let resolved = config.resolvedShortcuts().bindings
        XCTAssertEqual(resolved.count, 13)
        XCTAssertEqual(resolved.first { $0.action == .zone(2) }?.shortcut, custom)
        XCTAssertFalse(resolved.contains { $0.shortcut.keyCode == 19 }, "The default ⌃⌥2 is still registered.")

        config.setShortcut(nil, for: .zone(2))
        XCTAssertTrue(config.shortcuts.isEmpty)
        XCTAssertEqual(config.shortcut(for: .zone(2))?.keyCode, 19)
    }

    func testADefaultCanBeSwitchedOff() {
        var config = Config()
        config.setShortcut(.some(nil), for: .nextDisplay)
        XCTAssertNil(config.shortcut(for: .nextDisplay))
        let resolved = config.resolvedShortcuts()
        XCTAssertEqual(resolved.bindings.count, 12)
        XCTAssertFalse(resolved.bindings.contains { $0.action == .nextDisplay })
        XCTAssertTrue(resolved.conflicts.isEmpty)
    }

    func testZonesAboveNineAndLayoutsCanHaveShortcuts() {
        var config = Config()
        config.setShortcut(.some(Shortcut(keyCode: 29, modifiers: defaults)), for: .zone(10))
        config.setShortcut(.some(Shortcut(keyCode: 37, modifiers: defaults)), for: .layout(Templates.twoColumnsID))
        config.setShortcut(.some(Shortcut(keyCode: 45, modifiers: defaults)), for: .nextLayout)
        let actions = config.resolvedShortcuts().bindings.map(\.action)
        XCTAssertTrue(actions.contains(.zone(10)))
        XCTAssertTrue(actions.contains(.layout(Templates.twoColumnsID)))
        XCTAssertTrue(actions.contains(.nextLayout))
        XCTAssertEqual(config.sanitized().shortcuts.count, 3)
    }

    func testCustomShortcutTakesTheKeysOfADefault() {
        var config = Config()
        // ⌃⌥1 for the layout switch: zone 1 loses its default without being reported.
        config.setShortcut(.some(Shortcut(keyCode: 18, modifiers: [.option, .control])), for: .nextLayout)
        let resolved = config.resolvedShortcuts()
        XCTAssertEqual(resolved.bindings.filter { $0.shortcut.keyCode == 18 }.map(\.action), [.nextLayout])
        XCTAssertTrue(resolved.conflicts.isEmpty)
    }

    func testTwoCustomShortcutsOnTheSameKeysAreAConflict() {
        var config = Config()
        let keys = Shortcut(keyCode: 0, modifiers: defaults)
        config.setShortcut(.some(keys), for: .zone(10))
        config.setShortcut(.some(Shortcut(keyCode: 0, modifiers: [.option, .control])), for: .zone(11))
        let resolved = config.resolvedShortcuts()
        XCTAssertEqual(resolved.conflicts, [.zone(11)])
        XCTAssertEqual(resolved.bindings.filter { $0.shortcut.keyCode == 0 }.map(\.action), [.zone(10)])
    }

    func testBrokenEntriesAreDroppedOnLoad() throws {
        let json = #"""
            {"shortcuts": [
              {"action": "zone:10", "keyCode": 29, "modifiers": ["control", "control", "option"]},
              {"action": "zone:10", "keyCode": 30, "modifiers": ["control"]},
              {"action": "zone:11", "keyCode": 0, "modifiers": ["shift"]},
              {"action": "zone:12", "keyCode": 0},
              {"action": "zone:13", "keyCode": 999, "modifiers": ["control"]},
              {"action": "layout:gone", "keyCode": 1, "modifiers": ["control"]},
              {"action": "whatever", "keyCode": 1, "modifiers": ["control"]},
              {"action": "next"},
              {"action": "zone:14", "keyCode": 122}
            ]}
            """#
        let config = try JSONDecoder().decode(Config.self, from: Data(json.utf8)).sanitized()
        XCTAssertEqual(config.shortcuts.map(\.action), ["zone:10", "next", "zone:14"])
        XCTAssertEqual(config.shortcuts[0].shortcut, Shortcut(keyCode: 29, modifiers: [.control, .option]))
        XCTAssertNil(config.shortcuts[1].shortcut, "An entry without a key switches the default off.")
        XCTAssertEqual(config.shortcuts[2].shortcut?.displayName, "F1", "A function key needs no modifier.")
        XCTAssertTrue(try JSONDecoder().decode(Config.self, from: Data("{}".utf8)).shortcuts.isEmpty)
        let again = try JSONDecoder().decode(Config.self, from: JSONEncoder().encode(config))
        XCTAssertEqual(again.shortcuts, config.shortcuts)
    }

    // MARK: Other display

    private func screen(_ id: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> ScreenGeometry {
        let frame = CGRect(x: x, y: y, width: w, height: h)
        return ScreenGeometry(id: id, name: id, frame: frame, visibleFrame: frame)
    }

    func testDisplaysGoLeftToRightThenTopToBottomAndWrap() {
        let left = screen("left", -1920, 0, 1920, 1080), main = screen("main", 0, 0, 2560, 1440)
        let above = screen("above", 0, -1080, 1920, 1080)
        let all = [main, above, left]
        XCTAssertEqual(Geometry.ordered(all).map(\.id), ["left", "above", "main"])
        XCTAssertEqual(Geometry.screen(after: left, in: all, step: 1)?.id, "above")
        XCTAssertEqual(Geometry.screen(after: main, in: all, step: 1)?.id, "left")
        XCTAssertEqual(Geometry.screen(after: left, in: all, step: -1)?.id, "main")
        XCTAssertNil(Geometry.screen(after: main, in: [main], step: 1), "There is no other display.")
    }

    func testWindowInAZoneGoesToTheSameZoneNumber() {
        let a = screen("a", 0, 0, 1000, 800), b = screen("b", 1000, 0, 2000, 1000)
        let zonesA = [PlacedZone(id: 1, frame: CGRect(x: 0, y: 0, width: 500, height: 800)), PlacedZone(id: 2, frame: CGRect(x: 500, y: 0, width: 500, height: 800))]
        let zonesB = [PlacedZone(id: 1, frame: CGRect(x: 1000, y: 0, width: 1000, height: 1000)), PlacedZone(id: 2, frame: CGRect(x: 2000, y: 0, width: 1000, height: 1000))]
        let result = Geometry.frame(moving: zonesA[1].frame, from: a, zones: zonesA, to: b, zones: zonesB)
        XCTAssertEqual(result.frame, zonesB[1].frame)
        XCTAssertEqual(result.zone?.id, 2)
        // The other display has no zone 2: the window keeps its relative place.
        let fallback = Geometry.frame(moving: zonesA[1].frame, from: a, zones: zonesA, to: b, zones: [zonesB[0]])
        XCTAssertNil(fallback.zone)
        XCTAssertEqual(fallback.frame, CGRect(x: 2250, y: 100, width: 500, height: 800))
    }

    func testFreeWindowKeepsItsRelativePlaceAndFitsTheSmallerDisplay() {
        let big = screen("big", 0, 0, 3000, 2000), small = screen("small", 3000, 0, 1000, 800)
        let centred = Geometry.frame(moving: CGRect(x: 1300, y: 900, width: 400, height: 200), from: big, zones: [], to: small, zones: [])
        XCTAssertEqual(centred.frame, CGRect(x: 3300, y: 300, width: 400, height: 200))
        // Too large for the destination: shrunk to it and kept on screen.
        let large = Geometry.frame(moving: CGRect(x: 2000, y: 1000, width: 1000, height: 1000), from: big, zones: [], to: small, zones: [])
        XCTAssertEqual(large.frame, CGRect(x: 3000, y: 0, width: 1000, height: 800))
        let corner = Geometry.frame(moving: CGRect(x: 2700, y: 1800, width: 300, height: 200), from: big, zones: [], to: small, zones: [])
        XCTAssertTrue(small.visibleFrame.contains(corner.frame), "\(corner.frame)")
        XCTAssertEqual(corner.frame.maxX, small.visibleFrame.maxX)
    }
}
