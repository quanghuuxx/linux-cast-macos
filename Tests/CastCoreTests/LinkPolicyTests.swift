import XCTest
import CastCore

final class LinkPolicyTests: XCTestCase {
    func testBackoff() {
        var backoff = ReconnectBackoff()
        XCTAssertEqual((0..<5).map { _ in backoff.nextDelay() }, [0.5, 1, 2, 2, 2])
        backoff.reset()
        XCTAssertEqual(backoff.nextDelay(), 0.5)
    }

    func testHandshakeExpiresAfterThreeSeconds() {
        let watchdog = LinkWatchdog(now: 100)
        XCTAssertFalse(watchdog.isExpired(now: 102.9))
        XCTAssertTrue(watchdog.isExpired(now: 103))
    }

    func testMissingPongExpiresAfterFiveSeconds() {
        var watchdog = LinkWatchdog(now: 100)
        watchdog.acknowledge(now: 101)
        XCTAssertFalse(watchdog.isExpired(now: 105.9))
        XCTAssertTrue(watchdog.isExpired(now: 106))
        watchdog.pong(now: 105)
        XCTAssertFalse(watchdog.isExpired(now: 109.9))
        XCTAssertTrue(watchdog.isExpired(now: 110))
    }
}
