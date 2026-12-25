import AppKit
import CastCore

/// Dùng chung văn bản đã sao chép giữa Mac và Linux. Chỉ dùng trên luồng chính.
///
/// Clipboard của Mac chỉ được gửi khi người dùng chuyển sang cửa sổ app, không gửi mỗi lần sao chép ở app khác.
final class ClipboardController {
    /// Quy ước của các trình quản lý mật khẩu (nspasteboard.org) để đánh dấu nội dung không nên chia sẻ.
    private static let privateTypes: Set<NSPasteboard.PasteboardType> = [
        .init("org.nspasteboard.ConcealedType"),
        .init("org.nspasteboard.TransientType"),
    ]

    private let pasteboard: NSPasteboard
    private let send: (ClientMessage) -> Void
    /// Nội dung có số hiệu này đã giống nhau ở hai bên; nil khi mới kết nối.
    private var syncedChangeCount: Int?

    /// Bật khi đang kết nối và điện thoại có hỗ trợ.
    var isEnabled = false {
        didSet { if !isEnabled { syncedChangeCount = nil } }
    }

    init(pasteboard: NSPasteboard = .general, send: @escaping (ClientMessage) -> Void) {
        self.pasteboard = pasteboard
        self.send = send
    }

    /// Gửi clipboard của Mac nếu nó đã đổi từ lần trước. Gọi khi cửa sổ nhận tiêu điểm.
    func sendIfChanged() {
        guard isEnabled, pasteboard.changeCount != syncedChangeCount else { return }
        syncedChangeCount = pasteboard.changeCount
        guard Self.privateTypes.isDisjoint(with: pasteboard.types ?? []),
              let text = pasteboard.string(forType: .string), !text.isEmpty,
              text.utf8.count <= ProtocolLimits.maxClipboard
        else { return }
        send(.clipboard(text))
    }

    /// Nhận văn bản vừa sao chép bên Linux.
    func receive(_ text: String) {
        // Trùng nội dung thì để nguyên, để không làm mất định dạng của bản đang có trên Mac.
        guard isEnabled, !text.isEmpty, text != pasteboard.string(forType: .string) else { return }
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        syncedChangeCount = pasteboard.changeCount // không gửi ngược lại
    }
}
