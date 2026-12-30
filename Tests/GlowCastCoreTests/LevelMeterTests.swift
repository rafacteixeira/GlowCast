import XCTest
@testable import GlowCastCore

final class LevelMeterTests: XCTestCase {
    func testStartsSilent() {
        XCTAssertEqual(LevelMeter().fraction, 0)
        XCTAssertEqual(LevelMeter().zone, .silent)
    }

    func testZones() {
        XCTAssertEqual(LevelMeter.zone(-51), .silent)
        XCTAssertEqual(LevelMeter.zone(-50), .quiet)
        XCTAssertEqual(LevelMeter.zone(-24), .good)
        XCTAssertEqual(LevelMeter.zone(-4), .loud)
        XCTAssertEqual(LevelMeter.zone(0), .loud)
    }

    func testRisesAtOnceAndFallsGradually() {
        var m = LevelMeter()
        m.update(peak: -10, at: 0)
        XCTAssertEqual(m.level, -10)
        m.update(peak: -60, at: 0.5)
        XCTAssertEqual(m.level, -25)
        m.update(peak: -60, at: 5)
        XCTAssertEqual(m.level, -60)
    }

    func testZoneHoldsBetweenWords() {
        var m = LevelMeter()
        m.update(peak: -2, at: 0)
        m.update(peak: -60, at: 1.5)
        XCTAssertEqual(m.zone, .loud)
        m.update(peak: -60, at: 2)
        XCTAssertEqual(m.zone, .silent)
    }

    func testOutOfRangeInput() {
        var m = LevelMeter()
        m.update(peak: 6, at: 0)
        XCTAssertEqual(m.fraction, 1)
        m = LevelMeter()
        for bad in [-Double.infinity, .nan, -120] { m.update(peak: bad, at: 0) }
        XCTAssertEqual(m.fraction, 0)
    }
}
