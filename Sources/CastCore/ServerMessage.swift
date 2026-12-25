public enum ProtocolLimits {
    public static let version: UInt16 = 1
    public static let headerSize = 8
    public static let maxPayload = 16 * 1024 * 1024
    public static let maxClipboard = 1024 * 1024
}

/// Gặp lỗi này thì phải ngắt kết nối, vì không còn tin được vị trí trong luồng.
public enum ProtocolError: Error, Equatable {
    case payloadTooLarge(Int)
    case malformedPayload
}

public struct HelloAck: Equatable {
    public static let codecHEVC: UInt8 = 1

    public let version: UInt16
    public let width: UInt16
    public let height: UInt16
    public let fps: UInt16
    public let codec: UInt8
    public let capabilities: Capabilities
}

public struct VideoFrame: Equatable {
    public let isKeyframe: Bool
    public let ptsMicroseconds: UInt64
    public let sequence: UInt32
    /// Một khung hoàn chỉnh dạng Annex B.
    public let annexB: [UInt8]
}

public struct CursorShape: Equatable {
    public let width: UInt16
    public let height: UInt16
    public let hotX: UInt16
    public let hotY: UInt16
    /// BGRA nhân sẵn alpha; rỗng nghĩa là ẩn con trỏ.
    public let pixels: [UInt8]
}

/// Gói nhận từ điện thoại.
public enum ServerMessage: Equatable {
    case helloAck(HelloAck)
    /// VPS, SPS, PPS dạng Annex B.
    case videoConfig([UInt8])
    case videoFrame(VideoFrame)
    case cursorShape(CursorShape)
    case clipboard(String)
    case pong(token: UInt64)

    /// Trả về nil khi app không dùng loại gói này.
    init?(type: UInt8, flags: UInt8, payload: ArraySlice<UInt8>) throws {
        var reader = ByteReader(payload)

        switch PacketType(rawValue: type) {
        case .helloAck:
            let version: UInt16 = try reader.readLE()
            let width: UInt16 = try reader.readLE()
            let height: UInt16 = try reader.readLE()
            let fps: UInt16 = try reader.readLE()
            let codec: UInt8 = try reader.readLE()
            try reader.skip(3)
            let capabilities = Capabilities(rawValue: try reader.readLE())
            self = .helloAck(HelloAck(
                version: version, width: width, height: height, fps: fps,
                codec: codec, capabilities: capabilities
            ))
        case .videoConfig:
            self = .videoConfig(reader.rest())
        case .videoFrame:
            let pts: UInt64 = try reader.readLE()
            let sequence: UInt32 = try reader.readLE()
            self = .videoFrame(VideoFrame(
                isKeyframe: flags & 1 != 0, ptsMicroseconds: pts,
                sequence: sequence, annexB: reader.rest()
            ))
        case .cursorShape:
            let width: UInt16 = try reader.readLE()
            let height: UInt16 = try reader.readLE()
            let hotX: UInt16 = try reader.readLE()
            let hotY: UInt16 = try reader.readLE()
            let pixels = reader.rest()
            guard pixels.count == Int(width) * Int(height) * 4 else { throw ProtocolError.malformedPayload }
            self = .cursorShape(CursorShape(width: width, height: height, hotX: hotX, hotY: hotY, pixels: pixels))
        case .clipboardToMac:
            self = .clipboard(String(decoding: reader.rest(), as: UTF8.self))
        case .pong:
            self = .pong(token: try reader.readLE())
        default:
            return nil
        }
    }
}
