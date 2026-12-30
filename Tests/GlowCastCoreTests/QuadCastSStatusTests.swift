import XCTest
@testable import GlowCastCore

final class QuadCastSStatusTests: XCTestCase {
    // Codes captured from a real mic by turning the knob through all four positions.
    // Cardioid was checked against the knob; the rest follow from their order around it.
    func testKnobPositions() {
        let expected: [(UInt8, PickupPattern)] = [(3, .stereo), (2, .omnidirectional), (1, .cardioid), (0, .bidirectional)]
        for (code, pattern) in expected {
            XCTAssertEqual(QuadCastSStatusEvent(report: [0x05, 0x11, code, 0, 0, 0, 0, 0]), .pattern(pattern))
        }
    }

    func testTapMute() {
        XCTAssertEqual(QuadCastSStatusEvent(report: [0x05, 0x10, 0, 0, 0, 0, 0, 0]), .tapMute(true))
        XCTAssertEqual(QuadCastSStatusEvent(report: [0x05, 0x10, 1, 0, 0, 0, 0, 0]), .tapMute(false))
    }

    func testUnknownReportsAreIgnored() {
        let reports: [[UInt8]] = [[], [0x05], [0x05, 0x11], [0x05, 0x11, 4], [0x05, 0x10, 2],
                                  [0x05, 0x12, 0], [0x03, 0x11, 1]]
        for report in reports { XCTAssertNil(QuadCastSStatusEvent(report: report)) }
    }

    func testAudioDeviceMatching() {
        XCTAssertTrue(QuadCastSProtocol.isAudioDevice(modelUID: "HyperX QuadCast S:0951:171D"))
        XCTAssertFalse(QuadCastSProtocol.isAudioDevice(modelUID: "HyperX QuadCast 2 S:03F0:02B5"))
        XCTAssertFalse(QuadCastSProtocol.isAudioDevice(modelUID: ""))
    }
}
