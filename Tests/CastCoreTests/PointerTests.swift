import XCTest
import CastCore

final class PointerTests: XCTestCase {
    func testMovesAreMergedAndLastPositionIsKept() {
        var throttle = PointerThrottle()
        XCTAssertEqual(throttle.move(x: 1, y: 1, now: 10), .mouseMove(x: 1, y: 1))
        XCTAssertNil(throttle.move(x: 2, y: 2, now: 10.001))
        XCTAssertNil(throttle.move(x: 3, y: 3, now: 10.003))
        XCTAssertEqual(throttle.flush(now: 10.004), .mouseMove(x: 3, y: 3))
        XCTAssertNil(throttle.flush(now: 10.005))
        XCTAssertNil(throttle.move(x: 4, y: 4, now: 10.006))
        XCTAssertEqual(throttle.move(x: 5, y: 5, now: 10.009), .mouseMove(x: 5, y: 5))
    }

    func testTrackpadScroll() {
        XCTAssertEqual(
            ScrollConversion.message(deltaX: 0, deltaY: 10, isPrecise: true), .scroll(dx: 0, dy: -120))
        XCTAssertEqual(
            ScrollConversion.message(deltaX: -5, deltaY: -2.5, isPrecise: true), .scroll(dx: 60, dy: 30))
        XCTAssertNil(ScrollConversion.message(deltaX: 0, deltaY: 0, isPrecise: true))
    }

    func testWheelScrollIsAtLeastOneNotch() {
        XCTAssertEqual(
            ScrollConversion.message(deltaX: 0, deltaY: 0.1, isPrecise: false), .scroll(dx: 0, dy: -120))
        XCTAssertEqual(
            ScrollConversion.message(deltaX: 0, deltaY: -3.2, isPrecise: false), .scroll(dx: 0, dy: 360))
    }
}
