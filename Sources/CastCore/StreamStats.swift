/// Số đo của luồng video, gom theo từng khoảng giữa hai lần gọi `snapshot`. Thời gian tính bằng giây.
public struct StreamStats {
    public struct Timing: Equatable {
        public let average: Double
        public let peak: Double

        init?(_ samples: [Double]) {
            guard let peak = samples.max() else { return nil }
            average = samples.reduce(0, +) / Double(samples.count)
            self.peak = peak
        }
    }

    public struct Snapshot: Equatable {
        /// Số khung hiện lên màn hình mỗi giây; bằng 0 khi màn hình Linux đứng yên.
        public let framesPerSecond: Double
        public let megabitsPerSecond: Double
        public let decode: Timing?
        /// Từ lúc nhận đủ khung tới lúc giao lệnh vẽ cho Metal.
        public let receiveToSubmit: Timing?
        /// Từ lúc nhận đủ khung tới lúc hiện trên màn hình.
        public let receiveToDisplay: Timing?
        public let roundTrip: Double?
        /// Đã giải mã nhưng có khung mới hơn trước khi kịp vẽ. Tính từ lúc mở app.
        public let replacedFrames: Int
        /// Không giải mã được hoặc bỏ qua trong lúc chờ khung khóa. Tính từ lúc mở app.
        public let skippedFrames: Int
    }

    private var intervalStart: Double
    private var receivedBytes = 0
    private var decode: [Double] = []
    private var submit: [Double] = []
    private var display: [Double] = []
    private var roundTrip: Double?
    private var replacedFrames = 0
    private var skippedFrames = 0

    public init(now: Double) {
        intervalStart = now
    }

    public mutating func frameReceived(bytes: Int) { receivedBytes += bytes }
    public mutating func frameDecoded(duration: Double) { decode.append(duration) }
    public mutating func frameSubmitted(latency: Double) { submit.append(latency) }
    public mutating func frameDisplayed(latency: Double) { display.append(latency) }
    public mutating func frameReplaced() { replacedFrames += 1 }
    public mutating func frameSkipped() { skippedFrames += 1 }
    public mutating func pongReceived(roundTrip: Double) { self.roundTrip = roundTrip }

    /// Trả về số đo của khoảng vừa qua rồi bắt đầu khoảng mới.
    public mutating func snapshot(now: Double) -> Snapshot {
        let duration = max(now - intervalStart, 0.001)
        defer {
            intervalStart = now
            receivedBytes = 0
            decode.removeAll(keepingCapacity: true)
            submit.removeAll(keepingCapacity: true)
            display.removeAll(keepingCapacity: true)
        }
        return Snapshot(
            framesPerSecond: Double(display.count) / duration,
            megabitsPerSecond: Double(receivedBytes) * 8 / 1_000_000 / duration,
            decode: Timing(decode), receiveToSubmit: Timing(submit), receiveToDisplay: Timing(display),
            roundTrip: roundTrip, replacedFrames: replacedFrames, skippedFrames: skippedFrames
        )
    }
}
