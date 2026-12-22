import CoreGraphics
import XCTest

@testable import SnaplyCore

/// Boundary cases that a deliberate-mistake run showed the other tests missed.
final class EdgeCaseTests: XCTestCase {
    private func placed(_ id: Int, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> PlacedZone {
        PlacedZone(id: id, frame: CGRect(x: x, y: y, width: w, height: h))
    }

    // MARK: Which zone a window is in

    func testWindowMatchesTheZoneItSitsIn() {
        let zones = [placed(1, 0, 0, 500, 800), placed(2, 500, 0, 500, 800)]
        XCTAssertEqual(Geometry.zone(matching: CGRect(x: 500, y: 0, width: 500, height: 800), in: zones)?.id, 2)
        // Apps round their size: a few points off still counts.
        XCTAssertEqual(Geometry.zone(matching: CGRect(x: 4, y: 0, width: 490, height: 795), in: zones)?.id, 1)
        XCTAssertNil(Geometry.zone(matching: CGRect(x: 250, y: 100, width: 500, height: 400), in: zones))
    }

    func testToleranceIsInclusiveAndAppliesToEachSide() {
        let zones = [placed(1, 0, 0, 500, 800)]
        XCTAssertNotNil(Geometry.zone(matching: CGRect(x: 0, y: 0, width: 476, height: 776), in: zones, tolerance: 24))
        XCTAssertNil(Geometry.zone(matching: CGRect(x: 0, y: 0, width: 475, height: 800), in: zones, tolerance: 24))
        XCTAssertNil(Geometry.zone(matching: CGRect(x: 0, y: 0, width: 500, height: 775), in: zones, tolerance: 24))
        XCTAssertNil(Geometry.zone(matching: CGRect(x: 25, y: 0, width: 500, height: 800), in: zones, tolerance: 24))
        XCTAssertNil(Geometry.zone(matching: CGRect(x: 0, y: 25, width: 500, height: 800), in: zones, tolerance: 24))
    }

    func testClosestOfSeveralMatchingZonesWins() {
        // Two nearly identical zones (allowed when overlap is on): the better fit wins.
        let zones = [placed(1, 0, 0, 500, 800), placed(2, 10, 10, 500, 800)]
        XCTAssertEqual(Geometry.zone(matching: CGRect(x: 9, y: 9, width: 500, height: 800), in: zones)?.id, 2)
        XCTAssertEqual(Geometry.zone(matching: CGRect(x: 1, y: 1, width: 500, height: 800), in: zones)?.id, 1)
    }

    // MARK: Nearest display

    func testPointOutsideEveryDisplayGoesToTheNearestOne() {
        let left = ScreenGeometry(id: "L", name: "L", frame: CGRect(x: 0, y: 0, width: 1000, height: 800), visibleFrame: .zero)
        let right = ScreenGeometry(id: "R", name: "R", frame: CGRect(x: 1000, y: 200, width: 1000, height: 800), visibleFrame: .zero)
        let screens = [left, right]
        // Above the right display, in the corner the arrangement leaves empty.
        XCTAssertEqual(Geometry.screen(at: CGPoint(x: 1500, y: 150), in: screens)?.id, "R")
        // Below the left display.
        XCTAssertEqual(Geometry.screen(at: CGPoint(x: 300, y: 900), in: screens)?.id, "L")
        // Far left of everything, and far right.
        XCTAssertEqual(Geometry.screen(at: CGPoint(x: -400, y: 400), in: screens)?.id, "L")
        XCTAssertEqual(Geometry.screen(at: CGPoint(x: 2600, y: 400), in: screens)?.id, "R")
        // Diagonally off a corner: distance uses both axes.
        XCTAssertEqual(Geometry.screen(at: CGPoint(x: 990, y: 1100), in: screens)?.id, "R")
    }

    // MARK: Drawing a zone next to existing ones

    private let existing = [Zone(id: 1, x: 0.4, y: 0.4, width: 0.2, height: 0.2)]

    private func drawn(from a: (Double, Double), to b: (Double, Double)) -> Zone? {
        let rect = Zone(id: 9, x: min(a.0, b.0), y: min(a.1, b.1), width: abs(b.0 - a.0), height: abs(b.1 - a.1))
        return EditorGeometry.clipped(rect, anchoredAt: CGPoint(x: a.0, y: a.1), avoiding: existing)
    }

    private func assertZone(_ zone: Zone?, _ x: Double, _ y: Double, _ w: Double, _ h: Double, line: UInt = #line) {
        guard let zone else { return XCTFail("no zone", line: line) }
        XCTAssertEqual(zone.x, x, accuracy: 1e-9, line: line)
        XCTAssertEqual(zone.y, y, accuracy: 1e-9, line: line)
        XCTAssertEqual(zone.width, w, accuracy: 1e-9, line: line)
        XCTAssertEqual(zone.height, h, accuracy: 1e-9, line: line)
    }

    func testDrawingTowardsAZoneStopsAtItsNearEdge() {
        // From the left, dragging right across the zone: stops at its left edge.
        assertZone(drawn(from: (0.1, 0.45), to: (0.9, 0.55)), 0.1, 0.45, 0.3, 0.1)
        // From the right, dragging left: stops at its right edge and keeps the far side.
        assertZone(drawn(from: (0.9, 0.45), to: (0.1, 0.55)), 0.6, 0.45, 0.3, 0.1)
        // From above, dragging down.
        assertZone(drawn(from: (0.45, 0.1), to: (0.55, 0.9)), 0.45, 0.1, 0.1, 0.3)
        // From below, dragging up.
        assertZone(drawn(from: (0.45, 0.9), to: (0.55, 0.1)), 0.45, 0.6, 0.1, 0.3)
    }

    func testDrawingKeepsTheLargerRemainder() {
        // Starting at the top-left corner and covering the zone: cutting at its top
        // edge keeps 0.9 x 0.4, cutting at its left edge only 0.4 x 0.7.
        assertZone(drawn(from: (0, 0), to: (0.9, 0.7)), 0, 0, 0.9, 0.4)
        // And the other way round when the drawn rectangle is tall.
        assertZone(drawn(from: (0, 0), to: (0.7, 0.9)), 0, 0, 0.4, 0.9)
    }

    func testDrawingFromInsideAZoneGivesNothing() {
        XCTAssertNil(drawn(from: (0.5, 0.5), to: (0.9, 0.9)))
    }

    func testDrawingClearOfEveryZoneIsUntouched() {
        assertZone(drawn(from: (0.05, 0.05), to: (0.3, 0.3)), 0.05, 0.05, 0.25, 0.25)
        // Touching an edge is not overlapping.
        assertZone(drawn(from: (0.1, 0.4), to: (0.4, 0.6)), 0.1, 0.4, 0.3, 0.2)
    }

    // MARK: Dragging an edge towards a zone that is not attached to it

    func testFreeEdgeStopsAtTheNextZone() {
        // Zone 1 on the left with empty space, then zone 2 further right.
        let zones = [
            Zone(id: 1, x: 0, y: 0, width: 0.3, height: 1),
            Zone(id: 2, x: 0.6, y: 0, width: 0.4, height: 1),
        ]
        let grown = EditorGeometry.movingEdge(.right, ofZone: 1, to: 0.9, in: zones, minimum: 0.04)
        XCTAssertEqual(grown[0].width, 0.6, accuracy: 1e-9)
        XCTAssertEqual(grown[1], zones[1])

        let shrunk = EditorGeometry.movingEdge(.left, ofZone: 2, to: 0.1, in: zones, minimum: 0.04)
        XCTAssertEqual(shrunk[1].x, 0.3, accuracy: 1e-9)
        XCTAssertEqual(shrunk[1].width, 0.7, accuracy: 1e-9)
        XCTAssertEqual(shrunk[0], zones[0])
    }

    func testZoneBesideThePathDoesNotBlock() {
        // Zone 2 is to the right but lower down: it is not in zone 1's way.
        let zones = [
            Zone(id: 1, x: 0, y: 0, width: 0.3, height: 0.5),
            Zone(id: 2, x: 0.6, y: 0.5, width: 0.4, height: 0.5),
        ]
        let grown = EditorGeometry.movingEdge(.right, ofZone: 1, to: 0.9, in: zones, minimum: 0.04)
        XCTAssertEqual(grown[0].width, 0.9, accuracy: 1e-9)
    }

    func testSmallestLinkedZoneLimitsTheDivider() {
        // Two zones end at the divider; the narrow one decides how far left it can go.
        let zones = [
            Zone(id: 1, x: 0, y: 0, width: 0.5, height: 0.5),
            Zone(id: 2, x: 0.3, y: 0.5, width: 0.2, height: 0.5),
            Zone(id: 3, x: 0.5, y: 0, width: 0.5, height: 1),
        ]
        let moved = EditorGeometry.movingEdge(.left, ofZone: 3, to: 0.1, in: zones, minimum: 0.04)
        XCTAssertEqual(moved[2].x, 0.34, accuracy: 1e-9)
        XCTAssertEqual(moved[1].width, 0.04, accuracy: 1e-9)
        XCTAssertEqual(moved[0].width, 0.34, accuracy: 1e-9)
    }

    // MARK: Zone validation

    func testZoneFillingTheDisplayExactlyIsKeptAsWritten() {
        let third = Zone(id: 1, x: 2.0 / 3, y: 0, width: 1.0 / 3, height: 1)
        XCTAssertEqual(third.sanitized(), third)
    }

    func testZoneStickingOutIsClamped() {
        let zone = Zone(id: 1, x: 0.8, y: 0.9, width: 0.5, height: 0.5).sanitized()
        XCTAssertEqual(zone?.x ?? 0, 0.8, accuracy: 1e-9)
        XCTAssertEqual(zone?.width ?? 0, 0.2, accuracy: 1e-9)
        XCTAssertEqual(zone?.y ?? 0, 0.9, accuracy: 1e-9)
        XCTAssertEqual(zone?.height ?? 0, 0.1, accuracy: 1e-9)
    }

    func testSmallestAcceptedZoneAndJustBelow() {
        let limit = Zone.minimumSize / 2
        XCTAssertNotNil(Zone(id: 1, x: 0, y: 0, width: limit, height: limit).sanitized())
        XCTAssertNil(Zone(id: 1, x: 0, y: 0, width: limit * 0.9, height: 0.5).sanitized())
        XCTAssertNil(Zone(id: 1, x: 0, y: 0, width: 0.5, height: limit * 0.9).sanitized())
        // Clamping can make a zone too small as well: only a sliver is on the display.
        XCTAssertNil(Zone(id: 1, x: 0.99, y: 0, width: 0.5, height: 0.5).sanitized())
        XCTAssertNotNil(Zone(id: 1, x: 1 - limit, y: 0, width: 0.5, height: 0.5).sanitized())
    }

    // MARK: Drop targets

    func testDropTargetSitsInTheMiddleAndScalesWithTheZone() {
        let zone = CGRect(x: 100, y: 50, width: 1000, height: 1200)
        let target = Geometry.dropTarget(in: zone)
        XCTAssertEqual(target.midX, zone.midX, accuracy: 1)
        XCTAssertEqual(target.midY, zone.midY, accuracy: 1)
        XCTAssertEqual(target.size, CGSize(width: 500, height: 480))
        let medium = Geometry.dropTarget(in: CGRect(x: 0, y: 0, width: 500, height: 500))
        XCTAssertEqual(medium.size, CGSize(width: 250, height: 200))
        // No upper limit: a full-width zone on an ultrawide display gets a wide target.
        XCTAssertEqual(Geometry.dropTarget(in: CGRect(x: 0, y: 0, width: 3440, height: 1400)).size, CGSize(width: 1720, height: 560))
        // A narrow zone keeps a target worth aiming at.
        XCTAssertEqual(Geometry.dropTarget(in: CGRect(x: 0, y: 0, width: 200, height: 150)).size, CGSize(width: 120, height: 80))
    }

    func testDropTargetNeverFillsASmallZone() {
        for side in [30.0, 60, 100, 140] as [CGFloat] {
            let zone = CGRect(x: 0, y: 0, width: side, height: side)
            let target = Geometry.dropTarget(in: zone)
            XCTAssertTrue(zone.contains(target), "\(target) leaves \(zone)")
            XCTAssertLessThan(target.width, side)
            XCTAssertGreaterThan(target.width, 0)
            XCTAssertGreaterThan(target.height, 0)
        }
    }

    func testOnlyTheDropTargetSelectsAZone() {
        let zones = [placed(1, 0, 0, 500, 800), placed(2, 500, 0, 500, 800)]
        XCTAssertEqual(Geometry.zone(withDropTargetAt: CGPoint(x: 250, y: 400), in: zones)?.id, 1)
        XCTAssertEqual(Geometry.zone(withDropTargetAt: CGPoint(x: 750, y: 400), in: zones)?.id, 2)
        // Inside zone 1, but not on its target.
        XCTAssertNil(Geometry.zone(withDropTargetAt: CGPoint(x: 250, y: 100), in: zones))
        XCTAssertNil(Geometry.zone(withDropTargetAt: CGPoint(x: 40, y: 400), in: zones))
        // Just inside and just outside the target's left edge (250 wide, so 125...375).
        XCTAssertEqual(Geometry.zone(withDropTargetAt: CGPoint(x: 126, y: 400), in: zones)?.id, 1)
        XCTAssertNil(Geometry.zone(withDropTargetAt: CGPoint(x: 124, y: 400), in: zones))
        // And its top edge (320 high, so 240...560).
        XCTAssertEqual(Geometry.zone(withDropTargetAt: CGPoint(x: 250, y: 241), in: zones)?.id, 1)
        XCTAssertNil(Geometry.zone(withDropTargetAt: CGPoint(x: 250, y: 239), in: zones))
    }

    func testOverlappingDropTargetsGoToTheNearestMiddle() {
        let zones = [placed(1, 0, 0, 1000, 800), placed(2, 0, 0, 1100, 800)]
        XCTAssertEqual(Geometry.zone(withDropTargetAt: CGPoint(x: 500, y: 400), in: zones)?.id, 1)
        XCTAssertEqual(Geometry.zone(withDropTargetAt: CGPoint(x: 560, y: 400), in: zones)?.id, 2)
    }

    // MARK: What a drag shows

    func testDropTargetsAreOffByDefaultAndOptionalOnDisk() throws {
        XCTAssertFalse(Config().dropTargets)
        let old = try JSONDecoder().decode(Config.self, from: Data(#"{"gap": 8}"#.utf8))
        XCTAssertFalse(old.dropTargets)
        let on = try JSONDecoder().decode(Config.self, from: Data(#"{"dropTargets": true}"#.utf8))
        XCTAssertTrue(on.dropTargets)
        XCTAssertTrue(try JSONDecoder().decode(Config.self, from: JSONEncoder().encode(on)).dropTargets)
    }

    func testWhatADragShows() {
        var config = Config()
        XCTAssertNil(config.dragDisplay(triggerKeyHeld: false))
        XCTAssertEqual(config.dragDisplay(triggerKeyHeld: true), .zones)
        config.requireModifier = false
        XCTAssertEqual(config.dragDisplay(triggerKeyHeld: false), .zones)
        XCTAssertNil(config.dragDisplay(triggerKeyHeld: true))
        // Drop targets take over the drag without the key, whatever requireModifier says.
        for requireModifier in [true, false] {
            config.requireModifier = requireModifier
            config.dropTargets = true
            XCTAssertEqual(config.dragDisplay(triggerKeyHeld: false), .targets)
            XCTAssertEqual(config.dragDisplay(triggerKeyHeld: true), .zones)
        }
    }

    // MARK: Accessibility access

    func testAccessStatus() {
        XCTAssertEqual(AccessStatus(listed: true, refused: false), .granted)
        XCTAssertEqual(AccessStatus(listed: false, refused: false), .notGranted)
        // Not in the list wins: a refusal is then expected, not a stale entry.
        XCTAssertEqual(AccessStatus(listed: false, refused: true), .notGranted)
        XCTAssertEqual(AccessStatus(listed: true, refused: true), .stale)
    }

    // MARK: Diagnostic log

    private func temporaryLog(maxBytes: Int = 1024) -> DiagnosticLog {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("snaply-log-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return DiagnosticLog(url: folder.appendingPathComponent("snaply.log"), maxBytes: maxBytes, now: { Date(timeIntervalSince1970: 0) })
    }

    func testLogWritesNothingWhileOff() {
        let log = temporaryLog()
        var built = false
        log.log({ built = true; return "hello" }())
        log.flush()
        XCTAssertFalse(built, "The message was built although logging is off.")
        XCTAssertFalse(FileManager.default.fileExists(atPath: log.url.path))
        XCTAssertFalse(Config().diagnostics)
    }

    func testLogWritesTimestampedLinesInOrder() throws {
        let log = temporaryLog()
        log.isEnabled = true
        log.log("first")
        log.log("second\nstill second")
        XCTAssertEqual(log.tail(10), ["1970-01-01T00:00:00.000Z first", "1970-01-01T00:00:00.000Z second still second"])
        let permissions = try FileManager.default.attributesOfItem(atPath: log.url.path)[.posixPermissions] as? Int
        XCTAssertEqual(permissions, 0o600, "The log must be readable by its owner only.")
    }

    func testLogKeepsOnePreviousFileAndStaysSmall() throws {
        let log = temporaryLog(maxBytes: 400)
        log.isEnabled = true
        for index in 0..<60 { log.log("line \(index)") }
        let tail = log.tail(3)
        XCTAssertEqual(tail.map { $0.split(separator: " ").last.map(String.init) }, ["57", "58", "59"])
        for file in [log.url, log.previousURL] {
            let size = try XCTUnwrap(FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int)
            XCTAssertLessThanOrEqual(size, 400)
        }
        // Old lines are gone for good: only two files ever exist.
        XCTAssertFalse(log.tail(1000).contains { $0.hasSuffix("line 0") })
    }

    // MARK: Locked height

    private var rows: [Zone] {
        [
            Zone(id: 1, x: 0, y: 0, width: 1, height: 0.25),
            Zone(id: 2, x: 0, y: 0.25, width: 1, height: 0.5, fixedHeight: 600),
            Zone(id: 3, x: 0, y: 0.75, width: 1, height: 0.25),
        ]
    }

    func testLockedHeightIsKeptAndTheOtherRowsShareTheRest() {
        let resolved = Geometry.resolvingFixedSizes(rows, area: CGSize(width: 2000, height: 1500))
        XCTAssertEqual(resolved[1].height * 1500, 600, accuracy: 0.001)
        XCTAssertEqual(resolved[0].height * 1500, 450, accuracy: 0.001)
        XCTAssertEqual(resolved[2].height * 1500, 450, accuracy: 0.001)
        XCTAssertEqual(resolved[1].y * 1500, 450, accuracy: 0.001)
        XCTAssertEqual(resolved[2].y + resolved[2].height, 1, accuracy: 1e-9)
        // Widths are untouched, and the lock itself is still on the zone.
        XCTAssertEqual(resolved.map(\.width), [1, 1, 1])
        XCTAssertEqual(resolved[1].fixedHeight, 600)
        XCTAssertTrue(Geometry.fixedHeightsApply(rows, areaHeight: 1500))
    }

    func testLockedHeightFallsBackToProportionsOnAShortDisplay() {
        // 600 of 700 pt is more than the limit: plain fractions apply.
        XCTAssertEqual(Geometry.resolvingFixedSizes(rows, area: CGSize(width: 2000, height: 700)), rows)
        XCTAssertFalse(Geometry.fixedHeightsApply(rows, areaHeight: 700))
        XCTAssertFalse(Geometry.fixedHeightsApply(rows.map { Zone(id: $0.id, x: $0.x, y: $0.y, width: $0.width, height: $0.height) }, areaHeight: 1500))
    }

    func testLockedWidthAndHeightWorkTogetherAndApart() {
        let zones = [
            Zone(id: 1, x: 0, y: 0, width: 0.5, height: 0.5, fixedWidth: 800, fixedHeight: 400),
            Zone(id: 2, x: 0.5, y: 0, width: 0.5, height: 0.5),
            Zone(id: 3, x: 0, y: 0.5, width: 1, height: 0.5),
        ]
        let both = Geometry.resolvingFixedSizes(zones, area: CGSize(width: 2000, height: 1000))
        XCTAssertEqual(both[0].width * 2000, 800, accuracy: 0.001)
        XCTAssertEqual(both[0].height * 1000, 400, accuracy: 0.001)
        XCTAssertEqual(both[1].x * 2000, 800, accuracy: 0.001)
        XCTAssertEqual(both[2].y * 1000, 400, accuracy: 0.001)
        // Wide but short: the width lock holds, the height falls back on its own.
        let wideOnly = Geometry.resolvingFixedSizes(zones, area: CGSize(width: 2000, height: 450))
        XCTAssertEqual(wideOnly[0].width * 2000, 800, accuracy: 0.001)
        XCTAssertEqual(wideOnly[0].height, 0.5)
    }

    func testPlacementUsesTheLockedHeight() {
        let frame = CGRect(x: 0, y: 0, width: 2000, height: 1500)
        let screen = ScreenGeometry(id: "s", name: "s", frame: frame, visibleFrame: frame)
        let placed = Geometry.place(Layout(name: "rows", zones: rows), on: screen, gap: 0)
        XCTAssertEqual(placed[1].frame, CGRect(x: 0, y: 450, width: 2000, height: 600))
    }

    func testLockedHeightIsOptionalOnDiskAndSanitized() throws {
        let plain = try JSONDecoder().decode(Zone.self, from: Data(#"{"id":1,"x":0,"y":0,"width":1,"height":1}"#.utf8))
        XCTAssertNil(plain.fixedHeight)
        XCTAssertFalse(String(decoding: try JSONEncoder().encode(plain), as: UTF8.self).contains("fixedHeight"))
        XCTAssertNil(Zone(id: 1, x: 0, y: 0, width: 1, height: 0.5, fixedHeight: 3).sanitized()?.fixedHeight)
        XCTAssertEqual(Zone(id: 1, x: 0, y: 0, width: 1, height: 0.5, fixedHeight: 700.4).sanitized()?.fixedHeight, 700)
        XCTAssertEqual(Zone(id: 1, x: -0.2, y: 0, width: 1, height: 0.5, fixedHeight: 700).sanitized()?.fixedHeight, 700)
        let zone = Zone(id: 4, x: 0.1, y: 0.2, width: 0.3, height: 0.4, fixedWidth: 500, fixedHeight: 600)
        XCTAssertEqual(zone.transposed.transposed, zone)
        XCTAssertEqual(zone.transposed.fixedWidth, 600)
    }

    // MARK: Undo history

    func testHistoryUndoesAndRedoesInOrder() {
        var history = EditHistory<Int>()
        XCTAssertFalse(history.canUndo)
        history.record(before: 1, after: 2)
        history.record(before: 2, after: 3)
        history.record(before: 3, after: 3)  // nothing changed: not a step
        XCTAssertEqual(history.undo(from: 3), 2)
        XCTAssertEqual(history.undo(from: 2), 1)
        XCTAssertNil(history.undo(from: 1))
        XCTAssertTrue(history.canRedo)
        XCTAssertEqual(history.redo(from: 1), 2)
        XCTAssertEqual(history.redo(from: 2), 3)
        XCTAssertNil(history.redo(from: 3))
    }

    func testANewChangeDropsWhatWasUndoneAndOldStepsFallOff() {
        var history = EditHistory<Int>(limit: 3)
        history.record(before: 1, after: 2)
        XCTAssertEqual(history.undo(from: 2), 1)
        history.record(before: 1, after: 5)
        XCTAssertFalse(history.canRedo)
        for value in 5..<10 { history.record(before: value, after: value + 1) }
        XCTAssertEqual(history.undo(from: 10), 9)
        XCTAssertEqual(history.undo(from: 9), 8)
        XCTAssertEqual(history.undo(from: 8), 7)
        XCTAssertNil(history.undo(from: 7), "Only the last three steps are kept.")
    }

    // MARK: Typing a zone's numbers

    func testTypedWidthMovesTheSharedEdgeInATiledLayout() {
        let zones = [Zone(id: 1, x: 0, y: 0, width: 0.5, height: 1), Zone(id: 2, x: 0.5, y: 0, width: 0.5, height: 1)]
        let wider = EditorGeometry.setting(.width, ofZone: 1, to: 0.6, in: zones, allowOverlap: false)
        XCTAssertEqual(wider[0].width, 0.6, accuracy: 1e-9)
        XCTAssertEqual(wider[1].x, 0.6, accuracy: 1e-9)
        XCTAssertEqual(wider[1].width, 0.4, accuracy: 1e-9)
        // The zone at the right edge grows to the left: its right edge has nowhere to go.
        let right = EditorGeometry.setting(.width, ofZone: 2, to: 0.7, in: zones, allowOverlap: false)
        XCTAssertEqual(right[1].x, 0.3, accuracy: 1e-9)
        XCTAssertEqual(right[1].width, 0.7, accuracy: 1e-9)
        XCTAssertEqual(right[0].width, 0.3, accuracy: 1e-9)
        // x moves the left edge.
        let moved = EditorGeometry.setting(.x, ofZone: 2, to: 0.25, in: zones, allowOverlap: false)
        XCTAssertEqual(moved[0].width, 0.25, accuracy: 1e-9)
        XCTAssertEqual(moved[1].width, 0.75, accuracy: 1e-9)
    }

    func testTypedHeightWorksLikeWidth() {
        let zones = [Zone(id: 1, x: 0, y: 0, width: 1, height: 0.5), Zone(id: 2, x: 0, y: 0.5, width: 1, height: 0.5)]
        let taller = EditorGeometry.setting(.height, ofZone: 1, to: 0.75, in: zones, allowOverlap: false)
        XCTAssertEqual(taller[0].height, 0.75, accuracy: 1e-9)
        XCTAssertEqual(taller[1].y, 0.75, accuracy: 1e-9)
        let bottom = EditorGeometry.setting(.height, ofZone: 2, to: 0.2, in: zones, allowOverlap: false)
        XCTAssertEqual(bottom[1].y, 0.8, accuracy: 1e-9)
        XCTAssertEqual(bottom[0].height, 0.8, accuracy: 1e-9)
    }

    func testTypedNumbersNeverSqueezeANeighbourAway() {
        let zones = [Zone(id: 1, x: 0, y: 0, width: 0.5, height: 1), Zone(id: 2, x: 0.5, y: 0, width: 0.5, height: 1)]
        let greedy = EditorGeometry.setting(.width, ofZone: 1, to: 5, in: zones, allowOverlap: false)
        XCTAssertEqual(greedy[1].width, Zone.minimumSize, accuracy: 1e-9)
        XCTAssertEqual(greedy[0].width + greedy[1].width, 1, accuracy: 1e-9)
        XCTAssertEqual(EditorGeometry.setting(.width, ofZone: 1, to: .nan, in: zones, allowOverlap: false), zones)
        XCTAssertEqual(EditorGeometry.setting(.width, ofZone: 9, to: 0.3, in: zones, allowOverlap: false), zones)
    }

    func testTypedNumbersWithOverlapAllowedTouchOnlyThatZone() {
        let zones = [Zone(id: 1, x: 0.1, y: 0.1, width: 0.3, height: 0.3), Zone(id: 2, x: 0.2, y: 0.2, width: 0.5, height: 0.5)]
        let moved = EditorGeometry.setting(.x, ofZone: 1, to: 0.95, in: zones, allowOverlap: true)
        XCTAssertEqual(moved[0].x, 0.7, accuracy: 1e-9, "Moved, and kept on the display.")
        XCTAssertEqual(moved[0].width, 0.3)
        XCTAssertEqual(moved[1], zones[1])
        let resized = EditorGeometry.setting(.height, ofZone: 1, to: 2, in: zones, allowOverlap: true)
        XCTAssertEqual(resized[0].height, 0.9, accuracy: 1e-9)
        let tiny = EditorGeometry.setting(.width, ofZone: 1, to: 0, in: zones, allowOverlap: true)
        XCTAssertEqual(tiny[0].width, Zone.minimumSize)
    }
}
