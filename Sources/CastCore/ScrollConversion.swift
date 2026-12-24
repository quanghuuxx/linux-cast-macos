/// Đổi độ cuộn của macOS sang đơn vị giao thức: 120 là một nấc, dương là sang phải và xuống dưới.
/// macOS dùng dấu ngược lại: dương là cuộn lên và sang trái.
public enum ScrollConversion {
    /// Bàn di chuột: 10 điểm bằng một nấc ở tốc độ 1.
    private static let pointsPerNotch = 10.0

    /// `isPrecise` là `NSEvent.hasPreciseScrollingDeltas`; `speed` là hệ số người dùng chọn. Trả về nil khi không có gì để cuộn.
    public static func message(deltaX: Double, deltaY: Double, isPrecise: Bool, speed: Double) -> ClientMessage? {
        guard deltaX != 0 || deltaY != 0 else { return nil }
        func convert(_ delta: Double) -> Float {
            if isPrecise { return Float(0 - delta / pointsPerNotch * 120 * speed) }
            // Con lăn: macOS báo 0,1 dòng khi lăn chậm và nhiều dòng khi lăn nhanh; mỗi lần ít nhất một nấc.
            if delta == 0 { return 0 }
            let notches = max(1, delta.magnitude.rounded())
            return Float((delta > 0 ? -notches : notches) * 120 * speed)
        }
        return .scroll(dx: convert(deltaX), dy: convert(deltaY))
    }
}
