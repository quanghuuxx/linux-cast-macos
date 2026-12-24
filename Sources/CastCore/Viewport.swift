import CoreGraphics

/// Vị trí hình Linux trong cửa sổ và phép đổi tọa độ chuột.
/// Tọa độ cửa sổ tính bằng point, gốc ở góc dưới bên trái như AppKit.
public struct Viewport: Equatable {
    public enum Mode {
        /// Phóng vừa cửa sổ, giữ tỉ lệ.
        case fit
        /// Một pixel Linux bằng một pixel thật của màn hình; phần thừa bị cắt đều hai bên.
        case actualPixels
    }

    public let videoSize: CGSize
    /// Vùng hình, có thể lớn hơn cửa sổ ở chế độ `actualPixels`.
    public let contentRect: CGRect

    /// Trả về nil khi cửa sổ hoặc hình có kích thước bằng 0.
    public init?(viewSize: CGSize, videoSize: CGSize, backingScale: CGFloat, mode: Mode) {
        guard viewSize.width > 0, viewSize.height > 0, videoSize.width > 0, videoSize.height > 0 else { return nil }

        let scale: CGFloat
        switch mode {
        case .fit: scale = min(viewSize.width / videoSize.width, viewSize.height / videoSize.height)
        case .actualPixels: scale = 1 / backingScale
        }
        let size = CGSize(width: videoSize.width * scale, height: videoSize.height * scale)

        // Gốc nằm đúng ranh giới pixel thật để hình 1:1 không bị nhòe.
        func centered(_ outer: CGFloat, _ inner: CGFloat) -> CGFloat {
            ((outer - inner) / 2 * backingScale).rounded(.down) / backingScale
        }
        self.videoSize = videoSize
        contentRect = CGRect(
            origin: CGPoint(x: centered(viewSize.width, size.width), y: centered(viewSize.height, size.height)),
            size: size
        )
    }

    /// Đổi điểm trong cửa sổ sang pixel Linux (gốc trên bên trái), giới hạn trong khung hình.
    public func remotePoint(from point: CGPoint) -> (x: Float, y: Float) {
        let x = (point.x - contentRect.minX) / contentRect.width * videoSize.width
        let y = (contentRect.maxY - point.y) / contentRect.height * videoSize.height
        return (
            Float(min(max(x, 0), videoSize.width - 1)),
            Float(min(max(y, 0), videoSize.height - 1))
        )
    }
}
