import CastCore
import Foundation

/// `StreamStats` dùng chung giữa luồng mạng, giải mã, vẽ và luồng chính.
final class StatsRecorder {
    private let lock = NSLock()
    private var stats = StreamStats(now: StatsRecorder.now())

    func record(_ change: (inout StreamStats) -> Void) {
        lock.withLock { change(&stats) }
    }

    func snapshot() -> StreamStats.Snapshot {
        lock.withLock { stats.snapshot(now: Self.now()) }
    }

    /// Cùng đồng hồ với `MTLDrawable.presentedTime`.
    static func now() -> Double {
        ProcessInfo.processInfo.systemUptime
    }
}
