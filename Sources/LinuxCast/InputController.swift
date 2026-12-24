import AppKit
import CastCore

/// Đổi sự kiện chuột và phím của macOS thành gói gửi sang điện thoại. Chỉ dùng trên luồng chính.
final class InputController {
    private let send: (ClientMessage) -> Void
    private var keyboard: KeyboardState
    private var pointer = PointerThrottle()
    private var isFlushScheduled = false
    private var pressedButtons: Set<MouseButton> = []

    /// Chỉ gửi khi đang có hình.
    var isEnabled = false {
        didSet {
            guard isEnabled != oldValue else { return }
            // Lần trước có thể mất kết nối khi đang giữ phím, nên luôn bắt đầu từ trạng thái sạch.
            if isEnabled { send(.releaseAll) }
            forgetState()
        }
    }

    /// 1 là tốc độ gốc.
    var scrollSpeed = 1.0

    var commandMapping: CommandKeyMapping {
        get { keyboard.commandMapping }
        set { keyboard.commandMapping = newValue }
    }

    init(commandMapping: CommandKeyMapping, send: @escaping (ClientMessage) -> Void) {
        keyboard = KeyboardState(commandMapping: commandMapping)
        self.send = send
    }

    /// Gọi khi app sắp không còn nhận được sự kiện nhả phím: mất tiêu điểm, máy ngủ, mở menu.
    func releaseAll() {
        guard isEnabled else { return }
        send(.releaseAll)
        forgetState()
    }

    private func forgetState() {
        keyboard.reset()
        pressedButtons.removeAll()
        pointer = PointerThrottle()
    }

    // MARK: - Bàn phím

    /// Trả về true nếu sự kiện đã được xử lý và không nên chuyển tiếp cho AppKit.
    func handleKey(_ event: NSEvent) -> Bool {
        guard isEnabled else { return false }
        let events: [KeyEvent]
        switch event.type {
        case .keyDown:
            if Self.isReserved(event) { return false }
            events = keyboard.keyDown(event.keyCode)
        case .keyUp:
            events = keyboard.keyUp(event.keyCode)
        case .flagsChanged:
            events = keyboard.flagsChanged(event.keyCode, modifierFlags: event.modifierFlags.rawValue)
        default:
            return false
        }
        events.forEach { send(.key($0)) }
        return true
    }

    /// Phím tắt giữ lại cho app, khớp với menu trong `MainMenu`.
    private static func isReserved(_ event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "q": return modifiers == .command
        case "f":
            // macOS tự thêm 🌐F cho mục toàn màn hình, bên cạnh Cmd+Ctrl+F.
            return modifiers == [.command, .control]
                || (modifiers.isEmpty && event.modifierFlags.contains(.function))
        case "i": return modifiers == [.command, .shift]
        default: return false
        }
    }

    // MARK: - Chuột

    func move(to point: (x: Float, y: Float)) {
        guard isEnabled else { return }
        if let message = pointer.move(x: point.x, y: point.y, now: Self.now()) {
            send(message)
        } else if !isFlushScheduled {
            isFlushScheduled = true
            DispatchQueue.main.asyncAfter(deadline: .now() + PointerThrottle.interval) { [weak self] in
                self?.isFlushScheduled = false
                self?.flushPointer()
            }
        }
    }

    func press(_ button: MouseButton, at point: (x: Float, y: Float)) {
        guard isEnabled, pressedButtons.insert(button).inserted else { return }
        move(to: point)
        flushPointer()
        send(.mouseButton(button, down: true))
    }

    /// Bỏ qua nếu lần nhấn tương ứng chưa được gửi, chẳng hạn nhấn ở viền đen.
    func release(_ button: MouseButton, at point: (x: Float, y: Float)) {
        guard isEnabled, pressedButtons.remove(button) != nil else { return }
        move(to: point)
        flushPointer()
        send(.mouseButton(button, down: false))
    }

    func scroll(_ event: NSEvent) {
        guard isEnabled, let message = ScrollConversion.message(
            deltaX: event.scrollingDeltaX, deltaY: event.scrollingDeltaY,
            isPrecise: event.hasPreciseScrollingDeltas, speed: scrollSpeed
        ) else { return }
        flushPointer()
        send(message)
    }

    private func flushPointer() {
        guard isEnabled, let message = pointer.flush(now: Self.now()) else { return }
        send(message)
    }

    private static func now() -> Double {
        ProcessInfo.processInfo.systemUptime
    }
}
