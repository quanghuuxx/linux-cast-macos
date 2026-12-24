/// Quyết định khung nào được đưa vào bộ giải mã và khi nào phải xin khung khóa.
///
/// Khung sau cần khung trước, nên mất một khung hoặc giải mã lỗi thì phải bỏ qua tới khung khóa kế tiếp.
/// Thời gian tính bằng giây, theo đồng hồ bất kỳ không chạy lùi.
public struct FrameGate {
    private static let minimumRequestInterval = 0.5

    private var needsKeyframe = true
    private var lastSequence: UInt32?
    private var lastRequest: Double?

    public init() {}

    /// Trả về true nếu nên giải mã khung này.
    public mutating func shouldDecode(isKeyframe: Bool, sequence: UInt32) -> Bool {
        if let lastSequence, sequence != lastSequence &+ 1 { needsKeyframe = true }
        lastSequence = sequence
        if isKeyframe { needsKeyframe = false }
        return !needsKeyframe
    }

    /// Gọi khi giải mã lỗi hoặc khi bộ giải mã được tạo lại.
    public mutating func requireKeyframe() {
        needsKeyframe = true
    }

    /// Trả về true nếu cần gửi REQUEST_KEYFRAME ngay lúc này (tối đa 2 lần mỗi giây).
    public mutating func shouldRequestKeyframe(now: Double) -> Bool {
        guard needsKeyframe else { return false }
        if let lastRequest, now - lastRequest < Self.minimumRequestInterval { return false }
        lastRequest = now
        return true
    }
}
