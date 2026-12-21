import CoreGraphics
import XCTest

@testable import SnaplyCore

final class GeometryTests: XCTestCase {
    let visible = CGRect(x: 0, y: 25, width: 1920, height: 1055)

    func testZonesTileFlushWithoutGap() {
        let placed = Geometry.place(
            Templates.columns(3),
            on: ScreenGeometry(id: "a", name: "A", frame: CGRect(x: 0, y: 0, width: 1920, height: 1080), visibleFrame: visible),
            gap: 0
        )
        XCTAssertEqual(placed.count, 3)
        XCTAssertEqual(placed[0].frame.minX, 0)
        XCTAssertEqual(placed[0].frame.maxX, placed[1].frame.minX)
        XCTAssertEqual(placed[1].frame.maxX, placed[2].frame.minX)
        XCTAssertEqual(placed[2].frame.maxX, 1920)
        XCTAssertEqual(placed[0].frame.minY, 25)
        XCTAssertEqual(placed[0].frame.maxY, 1080)
    }

    func testGapIsUniformBetweenZonesAndAtEdges() {
        let layout = Templates.columns(2)
        let left = Geometry.frame(of: layout.zones[0], in: visible, gap: 10)
        let right = Geometry.frame(of: layout.zones[1], in: visible, gap: 10)
        XCTAssertEqual(left.minX, 10)
        XCTAssertEqual(left.minY, 35)
        XCTAssertEqual(right.minX - left.maxX, 10)
        XCTAssertEqual(visible.maxX - right.maxX, 10)
        XCTAssertEqual(visible.maxY - left.maxY, 10)
    }

    func testFramesAreIntegral() {
        let odd = CGRect(x: 0, y: 0, width: 1733, height: 977)
        for zone in Templates.columns(3).zones {
            let f = Geometry.frame(of: zone, in: odd, gap: 7)
            for value in [f.minX, f.minY, f.width, f.height] { XCTAssertEqual(value, value.rounded()) }
        }
    }

    func testFlipRoundTrips() {
        let rect = CGRect(x: 100, y: 200, width: 300, height: 400)
        let flipped = Geometry.flipped(rect, primaryHeight: 1080)
        XCTAssertEqual(flipped, CGRect(x: 100, y: 480, width: 300, height: 400))
        XCTAssertEqual(Geometry.flipped(flipped, primaryHeight: 1080), rect)
    }

    func testHitPicksZoneUnderPointer() {
        let placed = [
            PlacedZone(id: 1, frame: CGRect(x: 0, y: 0, width: 500, height: 1000)),
            PlacedZone(id: 2, frame: CGRect(x: 510, y: 0, width: 500, height: 1000)),
        ]
        XCTAssertEqual(Geometry.zones(at: CGPoint(x: 250, y: 500), in: placed, spanThreshold: 12).map(\.id), [1])
        XCTAssertEqual(Geometry.zones(at: CGPoint(x: 800, y: 500), in: placed, spanThreshold: 12).map(\.id), [2])
    }

    func testHitNearBorderSpansBothZones() {
        let placed = [
            PlacedZone(id: 1, frame: CGRect(x: 0, y: 0, width: 500, height: 1000)),
            PlacedZone(id: 2, frame: CGRect(x: 510, y: 0, width: 500, height: 1000)),
        ]
        let inGap = Geometry.zones(at: CGPoint(x: 505, y: 500), in: placed, spanThreshold: 12)
        XCTAssertEqual(inGap.map(\.id), [1, 2])
        XCTAssertEqual(Geometry.union(inGap), CGRect(x: 0, y: 0, width: 1010, height: 1000))
        let nearEdge = Geometry.zones(at: CGPoint(x: 499, y: 500), in: placed, spanThreshold: 12)
        XCTAssertEqual(nearEdge.map(\.id), [1, 2])
    }

    func testHitPrefersSmallestOfOverlappingZones() {
        let placed = [
            PlacedZone(id: 1, frame: CGRect(x: 0, y: 0, width: 1000, height: 1000)),
            PlacedZone(id: 2, frame: CGRect(x: 300, y: 300, width: 200, height: 200)),
        ]
        XCTAssertEqual(Geometry.zones(at: CGPoint(x: 400, y: 400), in: placed, spanThreshold: 12).map(\.id), [2])
        XCTAssertEqual(Geometry.zones(at: CGPoint(x: 100, y: 100), in: placed, spanThreshold: 12).map(\.id), [1])
    }

    func testHitOutsideEverythingIsEmpty() {
        let placed = [PlacedZone(id: 1, frame: CGRect(x: 0, y: 0, width: 100, height: 100))]
        XCTAssertTrue(Geometry.zones(at: CGPoint(x: 500, y: 500), in: placed, spanThreshold: 12).isEmpty)
        XCTAssertNil(Geometry.union([]))
    }

    func testScreenForWindowUsesLargestOverlapThenNearest() {
        let a = ScreenGeometry(id: "a", name: "A", frame: CGRect(x: 0, y: 0, width: 1000, height: 800), visibleFrame: .zero)
        let b = ScreenGeometry(id: "b", name: "B", frame: CGRect(x: 1000, y: 0, width: 1000, height: 800), visibleFrame: .zero)
        XCTAssertEqual(Geometry.screen(for: CGRect(x: 800, y: 100, width: 500, height: 300), in: [a, b])?.id, "b")
        XCTAssertEqual(Geometry.screen(for: CGRect(x: 100, y: 100, width: 500, height: 300), in: [a, b])?.id, "a")
        XCTAssertEqual(Geometry.screen(for: CGRect(x: 2500, y: 100, width: 100, height: 100), in: [a, b])?.id, "b")
        XCTAssertNil(Geometry.screen(for: .zero, in: []))
        XCTAssertEqual(Geometry.screen(at: CGPoint(x: 1500, y: 10), in: [a, b])?.id, "b")
        XCTAssertEqual(Geometry.screen(at: CGPoint(x: -50, y: 10), in: [a, b])?.id, "a")
    }

    func testNeighbourCyclesAndWraps() {
        let placed = (1...3).map { PlacedZone(id: $0, frame: CGRect(x: CGFloat($0 - 1) * 500, y: 0, width: 500, height: 800)) }
        XCTAssertEqual(Geometry.neighbour(of: placed[0].frame, in: placed, step: 1)?.id, 2)
        XCTAssertEqual(Geometry.neighbour(of: placed[2].frame, in: placed, step: 1)?.id, 1)
        XCTAssertEqual(Geometry.neighbour(of: placed[0].frame, in: placed, step: -1)?.id, 3)
        // Not in any zone: go to the nearest.
        XCTAssertEqual(Geometry.neighbour(of: CGRect(x: 1100, y: 200, width: 200, height: 200), in: placed, step: 1)?.id, 3)
        XCTAssertNil(Geometry.neighbour(of: .zero, in: [], step: 1))
    }

    func testZoneMatchingToleratesRounding() {
        let placed = [PlacedZone(id: 4, frame: CGRect(x: 0, y: 0, width: 500, height: 800))]
        XCTAssertEqual(Geometry.zone(matching: CGRect(x: 0, y: 0, width: 493, height: 790), in: placed)?.id, 4)
        XCTAssertNil(Geometry.zone(matching: CGRect(x: 0, y: 0, width: 300, height: 800), in: placed))
    }

    func testOriginForWindowThatRefusedItsSize() {
        let bounds = CGRect(x: 0, y: 25, width: 1000, height: 775)
        let target = CGRect(x: 500, y: 25, width: 500, height: 775)
        // Too big for the zone: pushed back on screen.
        XCTAssertEqual(
            Geometry.origin(forActualSize: CGSize(width: 700, height: 775), target: target, within: bounds),
            CGPoint(x: 300, y: 25))
        // Smaller than the zone: centred in it.
        XCTAssertEqual(
            Geometry.origin(forActualSize: CGSize(width: 400, height: 775), target: target, within: bounds),
            CGPoint(x: 550, y: 25))
        // Bigger than the whole display: pinned to the top-left.
        XCTAssertEqual(
            Geometry.origin(forActualSize: CGSize(width: 1500, height: 900), target: target, within: bounds),
            CGPoint(x: 0, y: 25))
    }
}

final class FixedWidthTests: XCTestCase {
    /// Medium | large (locked to 1720 pt) | two small stacked.
    let zones = [
        Zone(id: 1, x: 0, y: 0, width: 0.3, height: 1),
        Zone(id: 2, x: 0.3, y: 0, width: 0.45, height: 1, fixedWidth: 1720),
        Zone(id: 3, x: 0.75, y: 0, width: 0.25, height: 0.5),
        Zone(id: 4, x: 0.75, y: 0.5, width: 0.25, height: 0.5),
    ]

    func testFixedZoneKeepsItsWidthAndNeighboursShareTheRest() {
        let resolved = Geometry.resolvingFixedWidths(zones, areaWidth: 3440)
        XCTAssertEqual(resolved[1].width * 3440, 1720, accuracy: 0.001)
        // The sides keep their 0.30 : 0.25 proportion over the remaining half.
        XCTAssertEqual(resolved[0].width, 0.5 * 0.30 / 0.55, accuracy: 1e-9)
        XCTAssertEqual(resolved[2].width, 0.5 * 0.25 / 0.55, accuracy: 1e-9)
        XCTAssertEqual(resolved[0].x, 0)
        XCTAssertEqual(resolved[1].x, resolved[0].width, accuracy: 1e-9)
        XCTAssertEqual(resolved[2].x + resolved[2].width, 1, accuracy: 1e-9)
        XCTAssertEqual(resolved[3].x, resolved[2].x)  // stacked zones stay aligned
        XCTAssertEqual(resolved.map(\.y), zones.map(\.y))
    }

    func testSameWidthOnADifferentUltrawide() {
        let resolved = Geometry.resolvingFixedWidths(zones, areaWidth: 5120)
        XCTAssertEqual(resolved[1].width * 5120, 1720, accuracy: 0.001)
    }

    func testFallsBackToProportionsWhenItDoesNotFit() {
        XCTAssertEqual(Geometry.resolvingFixedWidths(zones, areaWidth: 1512), zones)  // laptop
        XCTAssertEqual(Geometry.resolvingFixedWidths(zones, areaWidth: 1920), zones)  // 1720 > 80 % of 1920
    }

    func testFixedWidthsApplyOnlyWhereTheyFit() {
        XCTAssertTrue(Geometry.fixedWidthsApply(zones, areaWidth: 3440))
        XCTAssertFalse(Geometry.fixedWidthsApply(zones, areaWidth: 1512))
        XCTAssertFalse(Geometry.fixedWidthsApply(Templates.ultrawide().zones, areaWidth: 3440))
    }

    func testNoFixedZonesIsUntouched() {
        let plain = Templates.ultrawide().zones
        XCTAssertEqual(Geometry.resolvingFixedWidths(plain, areaWidth: 3440), plain)
    }

    func testEverythingFixedIsLeftAlone() {
        let all = [Zone(id: 1, x: 0, y: 0, width: 1, height: 1, fixedWidth: 800)]
        XCTAssertEqual(Geometry.resolvingFixedWidths(all, areaWidth: 3440), all)
    }

    func testPlaceAppliesFixedWidth() {
        let screen = ScreenGeometry(
            id: "u", name: "U", frame: CGRect(x: 0, y: 0, width: 3440, height: 1440),
            visibleFrame: CGRect(x: 0, y: 0, width: 3440, height: 1440))
        let placed = Geometry.place(Layout(name: "x", zones: zones), on: screen, gap: 0)
        XCTAssertEqual(placed[1].frame.width, 1720)
        XCTAssertEqual(placed[0].frame.maxX, placed[1].frame.minX)
        XCTAssertEqual(placed[2].frame.maxX, 3440)
    }

    func testFixedWidthSurvivesSaveAndBadValuesAreDropped() throws {
        let data = try JSONEncoder().encode(zones[1])
        XCTAssertEqual(try JSONDecoder().decode(Zone.self, from: data), zones[1])
        XCTAssertFalse(String(decoding: try JSONEncoder().encode(zones[0]), as: UTF8.self).contains("fixedWidth"))
        XCTAssertNil(Zone(id: 1, x: 0, y: 0, width: 0.5, height: 1, fixedWidth: 3).sanitized()?.fixedWidth)
        XCTAssertNil(Zone(id: 1, x: 0, y: 0, width: 0.5, height: 1, fixedWidth: .infinity).sanitized()?.fixedWidth)
        XCTAssertEqual(Zone(id: 1, x: 0, y: 0, width: 0.5, height: 1, fixedWidth: 900).sanitized()?.fixedWidth, 900)
    }
}

final class TilingTests: XCTestCase {
    /// Left half | right half split into top and bottom.
    let zones = [
        Zone(id: 1, x: 0, y: 0, width: 0.5, height: 1),
        Zone(id: 2, x: 0.5, y: 0, width: 0.5, height: 0.5),
        Zone(id: 3, x: 0.5, y: 0.5, width: 0.5, height: 0.5),
    ]

    func coversEverythingWithoutOverlap(_ zones: [Zone], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(zones.reduce(0) { $0 + $1.width * $1.height }, 1, accuracy: 1e-9, file: file, line: line)
        for a in zones { for b in zones where a.id < b.id { XCTAssertFalse(EditorGeometry.overlaps(a, b), file: file, line: line) } }
    }

    func testDraggingASharedEdgeResizesBothSides() {
        let moved = EditorGeometry.movingEdge(.right, ofZone: 1, to: 0.6, in: zones, minimum: 0.04)
        XCTAssertEqual(moved[0].width, 0.6, accuracy: 1e-9)
        XCTAssertEqual(moved[1].x, 0.6, accuracy: 1e-9)
        XCTAssertEqual(moved[1].width, 0.4, accuracy: 1e-9)
        XCTAssertEqual(moved[2].x, 0.6, accuracy: 1e-9)  // both stacked zones follow
        coversEverythingWithoutOverlap(moved)
    }

    func testDraggingFromTheOtherSideIsTheSame() {
        let a = EditorGeometry.movingEdge(.right, ofZone: 1, to: 0.35, in: zones, minimum: 0.04)
        let b = EditorGeometry.movingEdge(.left, ofZone: 3, to: 0.35, in: zones, minimum: 0.04)
        XCTAssertEqual(a, b)
        coversEverythingWithoutOverlap(a)
    }

    func testInnerDividerOnlyMovesItsOwnNeighbours() {
        let moved = EditorGeometry.movingEdge(.bottom, ofZone: 2, to: 0.7, in: zones, minimum: 0.04)
        XCTAssertEqual(moved[0], zones[0])
        XCTAssertEqual(moved[1].height, 0.7, accuracy: 1e-9)
        XCTAssertEqual(moved[2].y, 0.7, accuracy: 1e-9)
        XCTAssertEqual(moved[2].height, 0.3, accuracy: 1e-9)
        coversEverythingWithoutOverlap(moved)
    }

    func testStopsAtMinimumSize() {
        let moved = EditorGeometry.movingEdge(.right, ofZone: 1, to: 0.99, in: zones, minimum: 0.1)
        XCTAssertEqual(moved[0].width, 0.9, accuracy: 1e-9)
        XCTAssertEqual(moved[1].width, 0.1, accuracy: 1e-9)
        let other = EditorGeometry.movingEdge(.right, ofZone: 1, to: 0.01, in: zones, minimum: 0.1)
        XCTAssertEqual(other[0].width, 0.1, accuracy: 1e-9)
    }

    func testEdgesOnTheSameLineButElsewhereAreNotDragged() {
        // Two separate pairs that both happen to have a divider at x = 0.5.
        let pairs = [
            Zone(id: 1, x: 0, y: 0, width: 0.5, height: 0.4), Zone(id: 2, x: 0.5, y: 0, width: 0.5, height: 0.4),
            Zone(id: 3, x: 0, y: 0.6, width: 0.5, height: 0.4), Zone(id: 4, x: 0.5, y: 0.6, width: 0.5, height: 0.4),
        ]
        let moved = EditorGeometry.movingEdge(.right, ofZone: 1, to: 0.7, in: pairs, minimum: 0.04)
        XCTAssertEqual(moved[1].x, 0.7, accuracy: 1e-9)
        XCTAssertEqual(moved[2], pairs[2])
        XCTAssertEqual(moved[3], pairs[3])
    }

    func testFreeEdgeGrowsIntoEmptySpaceAndStopsAtTheNextZone() {
        let apart = [Zone(id: 1, x: 0, y: 0, width: 0.3, height: 1), Zone(id: 2, x: 0.6, y: 0, width: 0.4, height: 1)]
        let partly = EditorGeometry.movingEdge(.right, ofZone: 1, to: 0.45, in: apart, minimum: 0.04)
        XCTAssertEqual(partly[0].width, 0.45, accuracy: 1e-9)
        XCTAssertEqual(partly[1], apart[1])
        let blocked = EditorGeometry.movingEdge(.right, ofZone: 1, to: 0.9, in: apart, minimum: 0.04)
        XCTAssertEqual(blocked[0].width, 0.6, accuracy: 1e-9)
        XCTAssertFalse(EditorGeometry.overlaps(blocked[0], blocked[1]))
    }

    func testDrawnZoneIsClippedAroundExistingOnes() {
        let existing = [Zone(id: 1, x: 0.5, y: 0, width: 0.5, height: 1)]
        let drawn = Zone(id: 2, x: 0.1, y: 0.1, width: 0.7, height: 0.5)
        let clipped = EditorGeometry.clipped(drawn, anchoredAt: CGPoint(x: 0.1, y: 0.1), avoiding: existing)
        XCTAssertEqual(clipped, Zone(id: 2, x: 0.1, y: 0.1, width: 0.4, height: 0.5))
        XCTAssertNil(EditorGeometry.clipped(drawn, anchoredAt: CGPoint(x: 0.7, y: 0.3), avoiding: existing))
        XCTAssertEqual(EditorGeometry.clipped(drawn, anchoredAt: CGPoint(x: 0.1, y: 0.1), avoiding: []), drawn)
    }

    func testSwappingPlacesKeepsNumbersAndTradesRectangles() {
        let swapped = EditorGeometry.swappingPlaces(1, 3, in: zones)
        XCTAssertEqual(swapped.first { $0.id == 1 }?.rect, zones[2].rect)
        XCTAssertEqual(swapped.first { $0.id == 3 }?.rect, zones[0].rect)
        XCTAssertEqual(swapped.first { $0.id == 2 }, zones[1])
        coversEverythingWithoutOverlap(swapped)
        XCTAssertEqual(EditorGeometry.swappingPlaces(1, 1, in: zones), zones)
        XCTAssertEqual(EditorGeometry.swappingPlaces(1, 9, in: zones), zones)
    }

    func testSnapDoesNotStickToWhereTheDragStarted() {
        let guides = [0.0, 0.5, 1.0]
        // Just off the start: free, even though 0.5 is a guide.
        XCTAssertEqual(EditorGeometry.snap(0.505, to: guides, threshold: 0.01, startingAt: 0.5), 0.505)
        // Away from the start: normal snapping to other guides.
        XCTAssertEqual(EditorGeometry.snap(0.995, to: guides, threshold: 0.01, startingAt: 0.5), 1.0)
        XCTAssertEqual(EditorGeometry.snap(0.7, to: guides, threshold: 0.01, startingAt: 0.5), 0.7)
    }

    func testAllowOverlapIsStoredAndDefaultsOff() throws {
        let plain = try JSONDecoder().decode(Layout.self, from: Data(#"{"id":"a","name":"A","zones":[]}"#.utf8))
        XCTAssertFalse(plain.allowOverlap)
        let layout = Layout(id: "b", name: "B", zones: zones, allowOverlap: true)
        XCTAssertEqual(try JSONDecoder().decode(Layout.self, from: JSONEncoder().encode(layout)), layout)
        XCTAssertTrue(layout.sanitized().allowOverlap)
    }
}

final class EditorGeometryTests: XCTestCase {
    func testSnapWithinThresholdOnly() {
        XCTAssertEqual(EditorGeometry.snap(0.49, to: [0, 0.5, 1], threshold: 0.02), 0.5)
        XCTAssertEqual(EditorGeometry.snap(0.4, to: [0, 0.5, 1], threshold: 0.02), 0.4)
        XCTAssertEqual(EditorGeometry.snap(0.4, to: [], threshold: 0.02), 0.4)
    }

    func testGuidesIncludeOtherZonesOnly() {
        let zones = [Zone(id: 1, x: 0.1, y: 0, width: 0.2, height: 1), Zone(id: 2, x: 0.6, y: 0.1, width: 0.1, height: 0.2)]
        let guides = EditorGeometry.guides(for: zones, excluding: 2)
        XCTAssertTrue(guides.x.contains(0.1))
        XCTAssertFalse(guides.x.contains(0.6))
    }

    func testSplit() {
        let (a, b) = EditorGeometry.split(Zone(id: 1, x: 0, y: 0, width: 1, height: 1), vertically: true, newID: 2)
        XCTAssertEqual(a, Zone(id: 1, x: 0, y: 0, width: 0.5, height: 1))
        XCTAssertEqual(b, Zone(id: 2, x: 0.5, y: 0, width: 0.5, height: 1))
        let (c, d) = EditorGeometry.split(a, vertically: false, newID: 3)
        XCTAssertEqual(c.height, 0.5)
        XCTAssertEqual(d, Zone(id: 3, x: 0, y: 0.5, width: 0.5, height: 0.5))
    }
}

final class ConfigTests: XCTestCase {
    func temporaryURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("snaply-tests-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("config.json")
    }

    func testMissingFileGivesDefaults() {
        let store = ConfigStore(url: temporaryURL())
        XCTAssertEqual(store.load(), .missing(Config()))
    }

    func testRoundTrip() throws {
        let store = ConfigStore(url: temporaryURL())
        var config = Config()
        config.dragModifier = .option
        config.gap = 12
        config.displayLayouts = ["display-1": Templates.threeColumnsID]
        try store.save(config)
        XCTAssertEqual(store.load(), .loaded(config))
    }

    func testPartialFileFallsBackToDefaultsPerKey() throws {
        let url = temporaryURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"gap": 20, "dragModifier": "control"}"#.utf8).write(to: url)
        guard case .loaded(let config) = ConfigStore(url: url).load() else { return XCTFail("expected a config") }
        XCTAssertEqual(config.gap, 20)
        XCTAssertEqual(config.dragModifier, .control)
        XCTAssertEqual(config.layouts, Templates.defaultLayouts())
        XCTAssertTrue(config.enabled)
    }

    func testInvalidFileIsReportedAndLeftAlone() throws {
        let url = temporaryURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let broken = Data(#"{"gap": "wide"}"#.utf8)
        try broken.write(to: url)
        guard case .invalid(let message) = ConfigStore(url: url).load() else { return XCTFail("expected invalid") }
        XCTAssertTrue(message.contains("gap"), message)
        XCTAssertEqual(try Data(contentsOf: url), broken)

        try Data("{ not json".utf8).write(to: url)
        guard case .invalid = ConfigStore(url: url).load() else { return XCTFail("expected invalid") }
    }

    func testBackUpKeepsTheUnreadableFile() throws {
        let url = temporaryURL()
        let store = ConfigStore(url: url)
        XCTAssertNil(store.backUpCurrentFile())  // nothing to back up yet
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let broken = Data("{ my layouts, with a typo".utf8)
        try broken.write(to: url)

        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let first = try XCTUnwrap(store.backUpCurrentFile(now: date))
        let second = try XCTUnwrap(store.backUpCurrentFile(now: date))  // same second: no clobbering
        XCTAssertNotEqual(first, second)
        XCTAssertTrue(first.lastPathComponent.hasPrefix("config.invalid-"))
        try store.save(Config())
        XCTAssertEqual(try Data(contentsOf: first), broken)
        XCTAssertEqual(try Data(contentsOf: second), broken)
        XCTAssertEqual(store.load(), .loaded(Config()))
    }

    func testWatcherSeesInPlaceEditsAndReplacedFiles() throws {
        let url = temporaryURL()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: url)

        var fired: XCTestExpectation?
        let watcher = ConfigWatcher(url: url, debounce: 0.05) { fired?.fulfill() }
        watcher.start()
        defer { watcher.stop() }

        func expectChange(_ name: String, _ edit: () throws -> Void) rethrows {
            let expectation = expectation(description: name)
            expectation.assertForOverFulfill = false
            fired = expectation
            try edit()
            wait(for: [expectation], timeout: 3)
            fired = nil
        }

        // Written into the existing file, the way VS Code and nano save.
        try expectChange("in place") {
            let handle = try FileHandle(forWritingTo: url)
            handle.seekToEndOfFile()
            handle.write(Data(" ".utf8))
            try handle.close()
        }
        // Replaced by a new file, the way Snaply itself and many editors save.
        try expectChange("replaced") { try Data("{ }".utf8).write(to: url, options: .atomic) }
        // And the new file is watched too.
        try expectChange("in place again") {
            let handle = try FileHandle(forWritingTo: url)
            handle.seekToEndOfFile()
            handle.write(Data(" ".utf8))
            try handle.close()
        }
        // Deleted and created again.
        try expectChange("deleted") { try FileManager.default.removeItem(at: url) }
        try expectChange("recreated") { try Data("{}".utf8).write(to: url) }
    }

    func testSanitizeRepairsBadValues() {
        var config = Config()
        config.gap = 500
        config.hotkeyModifiers = [.control, .control, .option]
        config.displayLayouts = ["d": "gone", "e": Templates.twoColumnsID]
        config.layouts.append(
            Layout(
                id: "custom", name: "",
                zones: [
                    Zone(id: 2, x: 0.5, y: 0, width: 0.9, height: 1),  // spills over the edge
                    Zone(id: 2, x: 0, y: 0, width: 0.5, height: 1),  // duplicate id
                    Zone(id: 1, x: 0, y: 0, width: 0.5, height: 1),
                    Zone(id: 0, x: 0, y: 0, width: 0.5, height: 1),  // ids start at 1
                    Zone(id: 5, x: 0.2, y: 0.2, width: 0, height: 0.5),  // empty
                    Zone(id: 6, x: .nan, y: 0, width: 0.5, height: 0.5),
                ]))
        let clean = config.sanitized()
        XCTAssertEqual(clean.gap, 64)
        XCTAssertEqual(clean.hotkeyModifiers, [.control, .option])
        XCTAssertEqual(clean.displayLayouts, ["e": Templates.twoColumnsID])
        let custom = clean.layout(withID: "custom")
        XCTAssertEqual(custom?.name, "Untitled")
        XCTAssertEqual(custom?.zones.map(\.id), [1, 2])
        XCTAssertEqual(custom?.zone(withID: 2), Zone(id: 2, x: 0.5, y: 0, width: 0.5, height: 1))
    }

    func testSanitizeNeverLeavesZeroLayouts() {
        var config = Config()
        config.layouts = []
        XCTAssertFalse(config.sanitized().layouts.isEmpty)
    }

    func testLayoutForDisplay() {
        var config = Config()
        XCTAssertEqual(config.layout(forDisplay: "x", aspectRatio: 16.0 / 9).id, Templates.twoColumnsID)
        XCTAssertEqual(config.layout(forDisplay: "x", aspectRatio: 21.0 / 9).id, Templates.ultrawideID)
        // A config written before the ultrawide layout existed still gets a sensible default.
        var older = config
        older.layouts.removeAll { $0.id == Templates.ultrawideID }
        XCTAssertEqual(older.layout(forDisplay: "x", aspectRatio: 21.0 / 9).id, Templates.threeColumnsID)
        config.displayLayouts["x"] = "priority"
        XCTAssertEqual(config.layout(forDisplay: "x", aspectRatio: 16.0 / 9).id, "priority")
        config.displayLayouts["x"] = "deleted"
        XCTAssertEqual(config.layout(forDisplay: "x", aspectRatio: 16.0 / 9).id, Templates.twoColumnsID)
    }

    func testNextFreeZoneID() {
        XCTAssertEqual(Layout(name: "a", zones: []).nextFreeZoneID, 1)
        XCTAssertEqual(Templates.columns(3).nextFreeZoneID, 4)
        let gappy = Layout(name: "b", zones: [Zone(id: 1, x: 0, y: 0, width: 1, height: 1), Zone(id: 3, x: 0, y: 0, width: 1, height: 1)])
        XCTAssertEqual(gappy.nextFreeZoneID, 2)
    }

    func testTemplatesAreValidAndCoverTheDisplay() {
        for layout in Templates.all() + Templates.defaultLayouts() {
            XCTAssertEqual(layout.sanitized().zones, layout.zones, layout.name)
            let total = layout.zones.reduce(0) { $0 + $1.width * $1.height }
            XCTAssertEqual(total, 1, accuracy: 1e-9, layout.name)
        }
    }

    func testModifierSymbolsUseCanonicalOrder() {
        XCTAssertEqual(ModifierKey.symbols(for: [.command, .shift, .control]), "⌃⇧⌘")
    }
}
