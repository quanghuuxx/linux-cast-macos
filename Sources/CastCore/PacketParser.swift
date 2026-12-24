/// Ghép các mẩu TCP thành gói hoàn chỉnh.
///
///     parser.append(bytes)
///     while let message = try parser.next() { ... }
public struct PacketParser {
    private var buffer: [UInt8] = []
    private var position = 0

    public init() {}

    public mutating func append<Bytes: Collection>(_ bytes: Bytes) where Bytes.Element == UInt8 {
        if position > 0 {
            buffer.removeFirst(position)
            position = 0
        }
        buffer.append(contentsOf: bytes)
    }

    /// Gói kế tiếp, hoặc nil khi chưa nhận đủ byte. Loại gói lạ được bỏ qua.
    public mutating func next() throws -> ServerMessage? {
        while buffer.count - position >= ProtocolLimits.headerSize {
            var header = ByteReader(buffer[position..<position + ProtocolLimits.headerSize])
            let type: UInt8 = try header.readLE()
            let flags: UInt8 = try header.readLE()
            try header.skip(2)
            let length = Int(try header.readLE(UInt32.self))
            guard length <= ProtocolLimits.maxPayload else { throw ProtocolError.payloadTooLarge(length) }

            let start = position + ProtocolLimits.headerSize
            guard buffer.count - start >= length else { return nil }
            position = start + length
            if let message = try ServerMessage(type: type, flags: flags, payload: buffer[start..<position]) {
                return message
            }
        }
        return nil
    }
}
