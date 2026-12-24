/// Khoảng chờ trước mỗi lần thử lại: 0,5 / 1 / 2 giây, sau đó cứ 2 giây một lần.
public struct ReconnectBackoff {
    private var attempt = 0

    public init() {}

    public mutating func nextDelay() -> Double {
        defer { attempt += 1 }
        return attempt < 2 ? [0.5, 1][attempt] : 2
    }

    /// Gọi khi đã kết nối được.
    public mutating func reset() {
        attempt = 0
    }
}

/// Phát hiện kết nối chết. Không dựa vào khung hình, vì màn hình đứng yên thì không có khung nào.
/// Thời gian tính bằng giây.
public struct LinkWatchdog {
    private static let handshakeTimeout = 3.0
    private static let pongTimeout = 5.0

    public private(set) var isAcknowledged = false
    private var lastHeard: Double

    public init(now: Double) {
        lastHeard = now
    }

    /// Đã nhận HELLO_ACK.
    public mutating func acknowledge(now: Double) {
        isAcknowledged = true
        lastHeard = now
    }

    /// Đã nhận PONG.
    public mutating func pong(now: Double) {
        lastHeard = now
    }

    public func isExpired(now: Double) -> Bool {
        now - lastHeard >= (isAcknowledged ? Self.pongTimeout : Self.handshakeTimeout)
    }
}
