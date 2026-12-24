/// Gộp các lần di chuột: tối đa một gói mỗi 4 ms, và không bao giờ bỏ mất vị trí cuối.
public struct PointerThrottle {
    public static let interval = 0.004

    private var pending: ClientMessage?
    private var lastSent = -Double.infinity

    public init() {}

    /// Trả về gói cần gửi ngay. Trả về nil thì phải gọi `flush` sau `interval` giây.
    public mutating func move(x: Float, y: Float, now: Double) -> ClientMessage? {
        pending = .mouseMove(x: x, y: y)
        return now - lastSent >= Self.interval ? flush(now: now) : nil
    }

    /// Vị trí chưa gửi, nếu có. Gọi trước khi gửi nút bấm hoặc cuộn.
    public mutating func flush(now: Double) -> ClientMessage? {
        guard let message = pending else { return nil }
        pending = nil
        lastSent = now
        return message
    }
}
