public struct Capabilities: OptionSet, Equatable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }

    public static let localCursor = Capabilities(rawValue: 1 << 0)
    public static let clipboard = Capabilities(rawValue: 1 << 1)
}

public enum MouseButton: UInt8 {
    case left = 1
    case middle = 2
    case right = 3
}

/// Gói gửi từ Mac tới điện thoại.
public enum ClientMessage: Equatable {
    case hello(width: UInt16, height: UInt16, fps: UInt16, bitrate: UInt32, capabilities: Capabilities)
    case mouseMove(x: Float, y: Float)
    case mouseButton(MouseButton, down: Bool)
    case scroll(dx: Float, dy: Float)
    case key(KeyEvent)
    case text(String)
    case releaseAll
    case requestKeyframe
    case clipboard(String)
    case ping(token: UInt64)

    public func encoded() -> [UInt8] {
        let type: PacketType
        var payload: [UInt8] = []

        switch self {
        case let .hello(width, height, fps, bitrate, capabilities):
            type = .hello
            payload += Array("LCST".utf8)
            payload.appendLE(ProtocolLimits.version)
            payload.appendLE(width)
            payload.appendLE(height)
            payload.appendLE(fps)
            payload.appendLE(bitrate)
            payload.appendLE(capabilities.rawValue)
        case let .mouseMove(x, y):
            type = .mouseMove
            payload.appendLE(x)
            payload.appendLE(y)
        case let .mouseButton(button, down):
            type = .mouseButton
            payload = [button.rawValue, down ? 1 : 0]
        case let .scroll(dx, dy):
            type = .scroll
            payload.appendLE(dx)
            payload.appendLE(dy)
        case let .key(event):
            type = .key
            payload.appendLE(event.code)
            payload.append(event.down ? 1 : 0)
        case let .text(string):
            type = .text
            payload = Array(string.utf8)
        case .releaseAll:
            type = .releaseAll
        case .requestKeyframe:
            type = .requestKeyframe
        case let .clipboard(string):
            type = .clipboardToPhone
            payload = Array(string.utf8)
        case let .ping(token):
            type = .ping
            payload.appendLE(token)
        }

        var packet: [UInt8] = [type.rawValue, 0, 0, 0]
        packet.appendLE(UInt32(payload.count))
        return packet + payload
    }
}
