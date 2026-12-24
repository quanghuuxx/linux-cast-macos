import XCTest
@testable import CastCore

final class StreamStatsTests: XCTestCase {
    func testSnapshotCoversOneInterval() {
        var stats = StreamStats(now: 10)
        for latency in [0.25, 0.75] {
            stats.frameReceived(bytes: 250_000)
            stats.frameDecoded(duration: latency / 2)
            stats.frameSubmitted(latency: latency)
            stats.frameDisplayed(latency: latency * 2)
        }
        stats.frameReplaced()
        stats.frameSkipped()
        stats.pongReceived(roundTrip: 0.5)

        let first = stats.snapshot(now: 12)
        XCTAssertEqual(first.framesPerSecond, 1)
        XCTAssertEqual(first.megabitsPerSecond, 2)
        XCTAssertEqual(first.decode, StreamStats.Timing([0.125, 0.375]))
        XCTAssertEqual(first.receiveToSubmit?.average, 0.5)
        XCTAssertEqual(first.receiveToSubmit?.peak, 0.75)
        XCTAssertEqual(first.receiveToDisplay?.average, 1)

        // Khoảng sau không có khung nào; số khung bị bỏ và PING gần nhất vẫn giữ.
        let idle = stats.snapshot(now: 13)
        XCTAssertEqual(idle.framesPerSecond, 0)
        XCTAssertEqual(idle.megabitsPerSecond, 0)
        XCTAssertNil(idle.decode)
        XCTAssertNil(idle.receiveToDisplay)
        XCTAssertEqual(idle.roundTrip, 0.5)
        XCTAssertEqual([idle.replacedFrames, idle.skippedFrames], [1, 1])
    }
}
