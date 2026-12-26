/// Các kích thước màn hình Linux có thể xin điện thoại. Giá trị thô là chiều cao, dùng để lưu lựa chọn.
public enum StreamResolution: Int, CaseIterable {
    /// Vừa khít màn hình Full HD.
    case fullHD = 1080
    /// Nét hơn trên màn Retina, tỉ lệ 16:10 gần với màn MacBook.
    case quadHD = 1440

    public var width: Int {
        switch self {
        case .fullHD: return 1920
        case .quadHD: return 2304
        }
    }

    public var height: Int { rawValue }
}
