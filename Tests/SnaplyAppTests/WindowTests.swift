import AppKit
import XCTest

@testable import SnaplyApp
import SnaplyCore

/// Snaply against a real window in another process.
final class WindowTests: XCTestCase {
    var target: TestWindow!
    var engine: SnapEngine!
    var screen: ScreenGeometry!
    var zones: [PlacedZone] = []

    override func setUpWithError() throws {
        try E2E.checkPreconditions()
        Accessibility.configureTimeout()
        engine = SnapEngine()
        // Three columns on every display, whatever its shape, so the tests know what to expect.
        var config = Config()
        let primary = try XCTUnwrap(Screens.all().first, "No display.")
        config.displayLayouts = Dictionary(uniqueKeysWithValues: Screens.all().map { ($0.geometry.id, Templates.threeColumnsID) })
        engine.config = config
        screen = primary.geometry
        zones = engine.placedZones(on: screen).sorted { $0.id < $1.id }
        XCTAssertEqual(zones.count, 3)
        target = try TestWindow()
    }

    override func tearDown() {
        target?.close()
        target = nil
    }

    private var home: CGRect {
        CGRect(x: screen.visibleFrame.minX + 60, y: screen.visibleFrame.minY + 60, width: 420, height: 320)
    }

    // MARK: Reading and setting a frame

    func testFrameCanBeSetAndReadBack() throws {
        let wanted = CGRect(x: screen.visibleFrame.minX + 40, y: screen.visibleFrame.minY + 50, width: 460, height: 340)
        let result = try XCTUnwrap(target.window.setFrame(wanted, within: screen.visibleFrame))
        assertFrame(result, equals: wanted, tolerance: 1, "setFrame returned")
        assertFrame(target.frame, equals: wanted, tolerance: 1, "Accessibility reports")
    }

    func testWindowServerAgreesWithAccessibility() throws {
        target.window.setFrame(home, within: screen.visibleFrame)
        XCTAssertTrue(
            E2E.wait(3) { self.target.serverWindow.map { Geometry.approximatelyEqual($0.bounds, self.home, tolerance: 2) } ?? false },
            "Window server bounds \(String(describing: target.serverWindow?.bounds)) differ from the frame set through Accessibility \(home).")
        // The mapping drag snapping depends on: server window -> Accessibility window.
        let server = try XCTUnwrap(target.serverWindow)
        let found = try XCTUnwrap(AXWindow.find(pid: server.pid, matching: server.bounds))
        assertFrame(found.frame ?? .null, equals: home, tolerance: 2)
        XCTAssertEqual(WindowServer.windowID(pid: target.pid, frame: home), server.id)
    }

    // MARK: Snapping

    func testSnappingPutsTheWindowExactlyInEachZone() {
        for zone in zones {
            let current = target.frame
            engine.snap(target.window, from: current, to: zone.frame, on: screen, windowID: target.serverWindow?.id, recheck: false)
            assertFrame(target.frame, equals: zone.frame, tolerance: 1, "zone \(zone.id):")
        }
    }

    func testShortcutActionsMoveTheFocusedWindow() {
        target.window.setFrame(home, within: screen.visibleFrame)
        target.activate()
        XCTAssertTrue(engine.perform(.zone(2)))
        assertFrame(target.frame, equals: zones[1].frame, tolerance: 1, "zone 2:")
        XCTAssertTrue(engine.perform(.next))
        assertFrame(target.frame, equals: zones[2].frame, tolerance: 1, "next goes to zone 3:")
        XCTAssertTrue(engine.perform(.next))
        assertFrame(target.frame, equals: zones[0].frame, tolerance: 1, "next wraps to zone 1:")
        XCTAssertTrue(engine.perform(.previous))
        assertFrame(target.frame, equals: zones[2].frame, tolerance: 1, "previous wraps to zone 3:")
        XCTAssertTrue(engine.perform(.previous))
        assertFrame(target.frame, equals: zones[1].frame, tolerance: 1, "previous goes to zone 2:")
        XCTAssertFalse(engine.perform(.zone(7)), "There is no zone 7.")
        assertFrame(target.frame, equals: zones[1].frame, tolerance: 1, "unchanged:")
    }

    func testWindowThatRefusesTheSizeStaysOnScreenAndAnchored() throws {
        target.close()
        // The zone at the right edge: a window too wide for it would hang off the display.
        let zone = zones[2]
        let minimum = CGSize(width: zone.frame.width + 160, height: 300)
        target = try TestWindow(minimumSize: minimum)
        engine.snap(target.window, from: target.frame, to: zone.frame, on: screen, windowID: nil, recheck: false)
        let frame = target.frame
        XCTAssertGreaterThanOrEqual(frame.width, minimum.width - 1, "The window should have refused to get this narrow.")
        XCTAssertEqual(frame.maxX, screen.visibleFrame.maxX, accuracy: 1, "Should end flush with the right edge, not past it: \(frame)")
        XCTAssertEqual(frame.minY, zone.frame.minY, accuracy: 1)
    }

    // MARK: Dragging

    private func titleBar(of frame: CGRect) -> CGPoint {
        CGPoint(x: frame.midX, y: frame.minY + 12)
    }

    func testShiftDragShowsZonesAndSnapsOnRelease() {
        let overlay = OverlayController()
        let drag = DragSnapController(engine: engine, overlay: overlay)
        drag.config = engine.config
        drag.start()
        defer { drag.stop() }
        XCTAssertTrue(drag.isRunning, "Event monitors could not be installed.")

        target.window.setFrame(home, within: screen.visibleFrame)
        target.activate()
        let zone = zones[1]
        var zonesWereShown = false
        Input.drag(
            from: titleBar(of: target.frame), to: CGPoint(x: zone.frame.midX, y: zone.frame.midY), flags: .maskShift,
            beforeRelease: { zonesWereShown = overlay.isVisible })
        XCTAssertTrue(zonesWereShown, "Zones were not showing during a Shift-drag: the move was not detected.")
        XCTAssertTrue(
            E2E.wait(3) { Geometry.approximatelyEqual(self.target.frame, zone.frame, tolerance: 2) },
            "After the drop the window is at \(target.frame), not in zone 2 \(zone.frame) (macOS \(E2E.osVersion)).")
        // Still there after the follow-up checks have run.
        E2E.pump(1.3)
        assertFrame(target.frame, equals: zone.frame, tolerance: 2, "after rechecks:")
        XCTAssertFalse(overlay.isVisible, "The overlay stayed on screen.")
    }

    func testDragWithoutTheTriggerKeyOnlyMovesTheWindow() {
        let overlay = OverlayController()
        let drag = DragSnapController(engine: engine, overlay: overlay)
        drag.config = engine.config
        drag.start()
        defer { drag.stop() }

        target.window.setFrame(home, within: screen.visibleFrame)
        target.activate()
        let start = titleBar(of: target.frame)
        let end = CGPoint(x: start.x + 150, y: start.y + 90)
        var zonesWereShown = false
        Input.drag(from: start, to: end, beforeRelease: { zonesWereShown = overlay.isVisible })
        E2E.pump(0.5)
        XCTAssertFalse(zonesWereShown, "Zones appeared without the trigger key.")
        assertFrame(target.frame, equals: home.offsetBy(dx: 150, dy: 90), tolerance: 3, "plain drag:")
    }

    // MARK: Moving to another desktop

    /// With one desktop there is nowhere to go, which is what a CI runner has.
    /// What can be checked there is that the gesture cleans up after itself.
    func testDesktopMoveGivesThePointerBackAndLeavesTheWindowInPlace() throws {
        try XCTSkipIf(DesktopMover.systemShortcut(next: true) == nil, "The macOS shortcut for moving a space is switched off.")
        let overlay = OverlayController()
        let drag = DragSnapController(engine: engine, overlay: overlay)
        var config = engine.config
        config.dropTargets = true  // every window drag would show targets
        drag.config = config
        drag.start()
        defer { drag.stop() }

        target.window.setFrame(home, within: screen.visibleFrame)
        target.activate()
        let parked = CGPoint(x: screen.visibleFrame.maxX - 40, y: screen.visibleFrame.maxY - 40)
        Input.mouse(.mouseMoved, at: parked)
        E2E.pump(0.2)

        var finished = false
        var targetsShown = false
        XCTAssertTrue(DesktopMover.move(target.window, frame: target.frame, next: true) { finished = true })
        XCTAssertTrue(DesktopMover.isRunning)
        XCTAssertFalse(DesktopMover.move(target.window, frame: target.frame, next: true), "A second move started while one was running.")
        XCTAssertTrue(E2E.wait(4) { targetsShown = targetsShown || overlay.isVisible; return finished }, "The move never finished.")
        E2E.pump(0.3)

        XCTAssertFalse(DesktopMover.isRunning)
        XCTAssertFalse(targetsShown, "Snaply's own gesture was taken for a window drag.")
        XCTAssertEqual(NSEvent.pressedMouseButtons, 0, "The mouse button was left down.")
        XCTAssertEqual(Screens.pointer.x, parked.x, accuracy: 2, "The pointer was not given back.")
        XCTAssertEqual(Screens.pointer.y, parked.y, accuracy: 2)
        assertFrame(target.frame, equals: home, tolerance: 2, "after the move:")
    }

    // MARK: Drop targets

    private func dropTargetController() -> (DragSnapController, OverlayController) {
        let overlay = OverlayController()
        let drag = DragSnapController(engine: engine, overlay: overlay)
        var config = engine.config
        config.dropTargets = true
        drag.config = config
        drag.start()
        return (drag, overlay)
    }

    func testPlainDragOntoADropTargetSnapsIntoThatZone() {
        let (drag, overlay) = dropTargetController()
        defer { drag.stop() }

        target.window.setFrame(home, within: screen.visibleFrame)
        target.activate()
        let zone = zones[1]
        let drop = Geometry.dropTarget(in: zone.frame)
        var shown = false
        Input.drag(
            from: titleBar(of: target.frame), to: CGPoint(x: drop.midX, y: drop.midY),
            beforeRelease: { shown = overlay.isVisible })
        XCTAssertTrue(shown, "Drop targets were not showing during a plain drag.")
        XCTAssertTrue(
            E2E.wait(3) { Geometry.approximatelyEqual(self.target.frame, zone.frame, tolerance: 2) },
            "After a drop on the target of zone 2 the window is at \(target.frame), not \(zone.frame) (macOS \(E2E.osVersion)).")
        E2E.pump(1.3)
        assertFrame(target.frame, equals: zone.frame, tolerance: 2, "after rechecks:")
        XCTAssertFalse(overlay.isVisible, "The overlay stayed on screen.")
    }

    func testPlainDragBesideADropTargetOnlyMovesTheWindow() {
        let (drag, overlay) = dropTargetController()
        defer { drag.stop() }

        target.window.setFrame(home, within: screen.visibleFrame)
        target.activate()
        // Well inside zone 2, but above its target.
        let zone = zones[1]
        let drop = Geometry.dropTarget(in: zone.frame)
        let start = titleBar(of: target.frame)
        let end = CGPoint(x: drop.midX, y: drop.minY - 40)
        XCTAssertTrue(zone.frame.contains(end))
        var shown = false
        Input.drag(from: start, to: end, beforeRelease: { shown = overlay.isVisible })
        E2E.pump(0.5)
        XCTAssertTrue(shown, "Drop targets were not showing during a plain drag.")
        assertFrame(
            target.frame, equals: home.offsetBy(dx: end.x - start.x, dy: end.y - start.y), tolerance: 3,
            "dropped beside the target:")
    }

    func testDragThatStartsOnADropTargetDoesNotSnap() {
        let (drag, _) = dropTargetController()
        defer { drag.stop() }

        // The title bar sits on the target of zone 2; a short move stays on it.
        let drop = Geometry.dropTarget(in: zones[1].frame)
        let placed = CGRect(x: drop.midX - home.width / 2, y: drop.midY - 14, width: home.width, height: home.height)
        target.window.setFrame(placed, within: screen.visibleFrame)
        E2E.wait(3) { self.target.serverWindow.map { Geometry.approximatelyEqual($0.bounds, placed, tolerance: 2) } ?? false }
        target.activate()
        let start = titleBar(of: target.frame)
        XCTAssertTrue(drop.contains(start), "The drag must start on the target for this test to mean anything.")
        let end = CGPoint(x: start.x + 20, y: start.y + 14)
        XCTAssertTrue(drop.contains(end))
        Input.drag(from: start, to: end)
        E2E.pump(0.5)
        XCTAssertEqual(target.frame.width, home.width, accuracy: 2, "A nudge on its own target resized the window.")
        XCTAssertEqual(target.frame.height, home.height, accuracy: 2, "A nudge on its own target resized the window.")
        XCTAssertNotEqual(target.frame.minX, placed.minX, accuracy: 2, "The window did not move at all.")
    }

    func testTriggerKeyStillUsesTheWholeZoneWithDropTargetsOn() {
        let (drag, overlay) = dropTargetController()
        defer { drag.stop() }

        target.window.setFrame(home, within: screen.visibleFrame)
        target.activate()
        // Zone 2: the test drag is 24 steps, and a first step longer than 24 pt reads as "not a window drag".
        let zone = zones[1]
        let drop = Geometry.dropTarget(in: zone.frame)
        var shown = false
        Input.drag(
            from: titleBar(of: target.frame), to: CGPoint(x: drop.midX, y: drop.minY - 40), flags: .maskShift,
            beforeRelease: { shown = overlay.isVisible })
        XCTAssertTrue(shown, "Zones were not showing during a Shift-drag with drop targets on.")
        XCTAssertTrue(
            E2E.wait(3) { Geometry.approximatelyEqual(self.target.frame, zone.frame, tolerance: 2) },
            "With the trigger key the window is at \(target.frame), not in zone 2 \(zone.frame).")
    }

    /// Snaps the window from `home` into each of the zones in turn and waits for the window server to agree.
    private func snapThrough(_ path: [PlacedZone]) {
        target.window.setFrame(home, within: screen.visibleFrame)
        E2E.wait(3) { self.target.serverWindow.map { Geometry.approximatelyEqual($0.bounds, self.home, tolerance: 2) } ?? false }
        for zone in path {
            engine.snap(target.window, from: target.frame, to: zone.frame, on: screen, windowID: target.serverWindow?.id, recheck: false)
            E2E.wait(3) { self.target.serverWindow.map { Geometry.approximatelyEqual($0.bounds, zone.frame, tolerance: 2) } ?? false }
        }
        target.activate()
    }

    private func assertOriginalSizeIsBack(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(
            E2E.wait(3) { abs(self.target.frame.width - self.home.width) <= 2 && abs(self.target.frame.height - self.home.height) <= 2 },
            "Size after dragging out of the zone is \(target.frame.size), expected the original \(home.size) (macOS \(E2E.osVersion)).",
            file: file, line: line)
    }

    func testDraggingASnappedWindowAwayRestoresItsSize() {
        let overlay = OverlayController()
        let drag = DragSnapController(engine: engine, overlay: overlay)
        drag.config = engine.config
        drag.start()
        defer { drag.stop() }

        snapThrough([zones[0]])
        let start = titleBar(of: target.frame)
        // Where there is room, the size comes back as soon as the window moves, not only at the drop.
        var sizeWhileDragging = CGSize.zero
        Input.drag(
            from: start, to: CGPoint(x: start.x + 120, y: start.y + 100),
            beforeRelease: { sizeWhileDragging = self.target.frame.size })
        XCTAssertEqual(sizeWhileDragging.width, home.width, accuracy: 2, "Width while still dragging (macOS \(E2E.osVersion))")
        XCTAssertEqual(sizeWhileDragging.height, home.height, accuracy: 2, "Height while still dragging (macOS \(E2E.osVersion))")
        assertOriginalSizeIsBack()
    }

    func testSizeIsRestoredAfterMovingFromZoneToZone() {
        let overlay = OverlayController()
        let drag = DragSnapController(engine: engine, overlay: overlay)
        drag.config = engine.config
        drag.start()
        defer { drag.stop() }

        // The size to restore is the one from before the first snap, not the first zone's.
        snapThrough([zones[1], zones[0]])
        let start = titleBar(of: target.frame)
        Input.drag(from: start, to: CGPoint(x: start.x + 120, y: start.y + 100))
        assertOriginalSizeIsBack()
    }

    func testSizeIsRestoredWhenLeavingAZoneAtTheScreenEdge() {
        let overlay = OverlayController()
        let drag = DragSnapController(engine: engine, overlay: overlay)
        drag.config = engine.config
        drag.start()
        defer { drag.stop() }

        // macOS clips a resize at the display edge, so the window cannot grow
        // back where it is; it has to once it has been dropped where there is room.
        snapThrough([zones[2]])
        XCTAssertLessThan(screen.visibleFrame.maxX - target.frame.minX, home.width, "The original width must not fit here for this test to mean anything.")
        let start = titleBar(of: target.frame)
        Input.drag(from: start, to: CGPoint(x: start.x - 150, y: start.y + 100))
        assertOriginalSizeIsBack()
    }

    func testWindowDroppedBackIntoAnEdgeZoneKeepsItsOriginalSize() {
        let overlay = OverlayController()
        let drag = DragSnapController(engine: engine, overlay: overlay)
        drag.config = engine.config
        drag.start()
        defer { drag.stop() }

        // Picked up in the right-edge zone and dropped back into it with the
        // trigger key: the old size never fitted in between, and must not be forgotten.
        snapThrough([zones[2]])
        let edge = zones[2]
        var start = titleBar(of: target.frame)
        Input.drag(from: start, to: CGPoint(x: start.x - 20, y: start.y + 60), flags: .maskShift)
        XCTAssertTrue(
            E2E.wait(3) { Geometry.approximatelyEqual(self.target.frame, edge.frame, tolerance: 2) },
            "Not back in zone 3: \(target.frame)")
        E2E.pump(1.3)
        start = titleBar(of: target.frame)
        Input.drag(from: start, to: CGPoint(x: start.x - 150, y: start.y + 100))
        assertOriginalSizeIsBack()
    }
}
