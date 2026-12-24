public struct KeyEvent: Equatable {
    /// Mã evdev, không cộng 8.
    public let code: UInt16
    public let down: Bool

    public init(code: UInt16, down: Bool) {
        self.code = code
        self.down = down
    }
}

/// Theo dõi phím vật lý đang giữ và cho biết cần gửi gì sang Linux.
///
/// Nhiều phím Mac có thể thành cùng một mã evdev (Cmd và Ctrl): chỉ gửi nhấn ở phím đầu tiên
/// và gửi nhả khi phím cuối cùng được nhả.
public struct KeyboardState {
    public var commandMapping: CommandKeyMapping

    /// Mã phím Mac → mã evdev đã gửi lúc nhấn, để nhả đúng mã kể cả khi đổi tùy chọn giữa chừng.
    private var held: [UInt16: UInt16] = [:]

    public init(commandMapping: CommandKeyMapping = .control) {
        self.commandMapping = commandMapping
    }

    public mutating func keyDown(_ macKeyCode: UInt16) -> [KeyEvent] {
        guard held[macKeyCode] == nil,
              let code = KeyMap.evdevCode(forMacKeyCode: macKeyCode, command: commandMapping)
        else { return [] }
        let alreadyDown = held.values.contains(code)
        held[macKeyCode] = code
        return alreadyDown ? [] : [KeyEvent(code: code, down: true)]
    }

    public mutating func keyUp(_ macKeyCode: UInt16) -> [KeyEvent] {
        guard let code = held.removeValue(forKey: macKeyCode), !held.values.contains(code) else { return [] }
        return [KeyEvent(code: code, down: false)]
    }

    /// Xử lý `flagsChanged`. `modifierFlags` là `NSEvent.modifierFlags.rawValue`.
    public mutating func flagsChanged(_ macKeyCode: UInt16, modifierFlags: UInt) -> [KeyEvent] {
        if macKeyCode == KeyMap.capsLock {
            // macOS chỉ báo Caps Lock đổi trạng thái, không báo nhấn và nhả riêng.
            return keyDown(macKeyCode) + keyUp(macKeyCode)
        }
        guard let mask = Self.deviceMasks[macKeyCode] else { return [] }
        return modifierFlags & mask != 0 ? keyDown(macKeyCode) : keyUp(macKeyCode)
    }

    /// Quên mọi phím đang giữ. Bên gọi gửi RELEASE_ALL nếu còn kết nối.
    public mutating func reset() {
        held.removeAll()
    }

    /// Bit riêng cho từng bên trái/phải (`NX_DEVICE...KEYMASK` trong IOLLEvent.h).
    /// Cờ chung như `.shift` không đủ: nhả một Shift khi còn giữ Shift kia thì cờ vẫn bật.
    private static let deviceMasks: [UInt16: UInt] = [
        59: 0x0001, 62: 0x2000, // Ctrl
        56: 0x0002, 60: 0x0004, // Shift
        55: 0x0008, 54: 0x0010, // Cmd
        58: 0x0020, 61: 0x0040, // Option
    ]
}
