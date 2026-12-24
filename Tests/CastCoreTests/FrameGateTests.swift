import XCTest
import CastCore

final class FrameGateTests: XCTestCase {
    func testWaitsForFirstKeyframe() {
        var gate = FrameGate()
        XCTAssertFalse(gate.shouldDecode(isKeyframe: false, sequence: 5))
        XCTAssertTrue(gate.shouldRequestKeyframe(now: 0))
        XCTAssertTrue(gate.shouldDecode(isKeyframe: true, sequence: 6))
        XCTAssertTrue(gate.shouldDecode(isKeyframe: false, sequence: 7))
        XCTAssertFalse(gate.shouldRequestKeyframe(now: 10))
    }

    func testSequenceGapSkipsUntilKeyframe() {
        var gate = FrameGate()
        XCTAssertTrue(gate.shouldDecode(isKeyframe: true, sequence: 0))
        XCTAssertFalse(gate.shouldDecode(isKeyframe: false, sequence: 2))
        XCTAssertFalse(gate.shouldDecode(isKeyframe: false, sequence: 3))
        XCTAssertTrue(gate.shouldDecode(isKeyframe: true, sequence: 4))
    }

    func testSequenceWrapsAround() {
        var gate = FrameGate()
        XCTAssertTrue(gate.shouldDecode(isKeyframe: true, sequence: .max))
        XCTAssertTrue(gate.shouldDecode(isKeyframe: false, sequence: 0))
    }

    func testDecodeFailureRequestsAtMostTwicePerSecond() {
        var gate = FrameGate()
        XCTAssertTrue(gate.shouldDecode(isKeyframe: true, sequence: 0))
        gate.requireKeyframe()
        XCTAssertFalse(gate.shouldDecode(isKeyframe: false, sequence: 1))
        XCTAssertTrue(gate.shouldRequestKeyframe(now: 1))
        XCTAssertFalse(gate.shouldRequestKeyframe(now: 1.4))
        XCTAssertTrue(gate.shouldRequestKeyframe(now: 1.5))
    }
}
