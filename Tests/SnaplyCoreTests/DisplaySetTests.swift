import XCTest

@testable import SnaplyCore

/// Layouts remembered per combination of connected displays.
final class DisplaySetTests: XCTestCase {
    private let laptop = "LAPTOP", desk = "DESK", office = "OFFICE"

    private func name(_ config: Config, _ display: String, with connected: [String]) -> String {
        config.layout(forDisplay: display, aspectRatio: 1.6, connected: connected).id
    }

    func testOffByDefaultOneChoicePerDisplay() {
        var config = Config()
        XCTAssertFalse(config.layoutsPerDisplaySet)
        config.assign(layout: Templates.threeColumnsID, toDisplay: laptop, connected: [laptop, desk])
        XCTAssertTrue(config.displaySetLayouts.isEmpty)
        XCTAssertEqual(name(config, laptop, with: [laptop]), Templates.threeColumnsID)
        XCTAssertEqual(name(config, laptop, with: [laptop, desk]), Templates.threeColumnsID)
    }

    func testTheSameDisplayCanDifferByWhatElseIsConnected() {
        var config = Config(layoutsPerDisplaySet: true)
        config.assign(layout: Templates.twoColumnsID, toDisplay: laptop, connected: [laptop])
        config.assign(layout: Templates.threeColumnsID, toDisplay: laptop, connected: [desk, laptop])
        XCTAssertEqual(name(config, laptop, with: [laptop]), Templates.twoColumnsID)
        XCTAssertEqual(name(config, laptop, with: [laptop, desk]), Templates.threeColumnsID)
        XCTAssertEqual(name(config, laptop, with: [desk, laptop]), Templates.threeColumnsID, "The order displays are listed in does not matter.")
        // A combination nothing was chosen for uses the display's first choice.
        XCTAssertEqual(name(config, laptop, with: [laptop, office]), Templates.twoColumnsID)
    }

    func testAChoiceMadeBeforeTheOptionWasOnStaysTheFallback() {
        var config = Config()
        config.assign(layout: Templates.twoColumnsID, toDisplay: laptop, connected: [laptop])
        config.layoutsPerDisplaySet = true
        config.assign(layout: Templates.threeColumnsID, toDisplay: laptop, connected: [laptop, desk])
        XCTAssertEqual(config.displayLayouts[laptop], Templates.twoColumnsID, "The general choice was overwritten.")
        XCTAssertEqual(name(config, laptop, with: [laptop]), Templates.twoColumnsID)
        XCTAssertEqual(name(config, laptop, with: [laptop, desk]), Templates.threeColumnsID)
        // Switching the option off brings the simple behaviour back, and keeps what was remembered.
        config.layoutsPerDisplaySet = false
        XCTAssertEqual(name(config, laptop, with: [laptop, desk]), Templates.twoColumnsID)
        XCTAssertFalse(config.displaySetLayouts.isEmpty)
    }

    func testAnUnseenDisplayStillGetsADefaultByShape() {
        let config = Config(layoutsPerDisplaySet: true)
        XCTAssertEqual(config.layout(forDisplay: desk, aspectRatio: 2.4, connected: [desk, laptop]).id, Templates.ultrawideID)
        XCTAssertEqual(name(config, laptop, with: [desk, laptop]), Templates.twoColumnsID)
    }

    func testChoicesForLayoutsThatAreGoneAreDroppedOnLoad() throws {
        var config = Config(layoutsPerDisplaySet: true)
        config.assign(layout: Templates.threeColumnsID, toDisplay: laptop, connected: [laptop, desk])
        config.assign(layout: "gone", toDisplay: desk, connected: [laptop, desk])
        config.assign(layout: "gone", toDisplay: office, connected: [office])
        let clean = config.sanitized()
        XCTAssertEqual(clean.displaySetLayouts, [Config.displaySetKey([laptop, desk]): [laptop: Templates.threeColumnsID]])
        let again = try JSONDecoder().decode(Config.self, from: JSONEncoder().encode(clean))
        XCTAssertEqual(again, clean)
        let old = try JSONDecoder().decode(Config.self, from: Data("{}".utf8))
        XCTAssertFalse(old.layoutsPerDisplaySet)
        XCTAssertTrue(old.displaySetLayouts.isEmpty)
    }
}
