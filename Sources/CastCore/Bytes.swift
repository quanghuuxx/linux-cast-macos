/// Mọi số trong giao thức đều little-endian, xếp liền nhau.
extension Array where Element == UInt8 {
    mutating func appendLE<T: FixedWidthInteger>(_ value: T) {
        for shift in stride(from: 0, to: T.bitWidth, by: 8) {
            append(UInt8(truncatingIfNeeded: value >> shift))
        }
    }

    mutating func appendLE(_ value: Float) {
        appendLE(value.bitPattern)
    }
}

/// Đọc tuần tự dữ liệu của một gói; thiếu byte thì báo gói hỏng.
struct ByteReader {
    private let bytes: ArraySlice<UInt8>
    private var position: Int

    init(_ bytes: ArraySlice<UInt8>) {
        self.bytes = bytes
        position = bytes.startIndex
    }

    mutating func readLE<T: FixedWidthInteger>(_: T.Type = T.self) throws -> T {
        var value: T = 0
        for (index, byte) in try take(T.bitWidth / 8).enumerated() {
            value |= T(truncatingIfNeeded: byte) << (index * 8)
        }
        return value
    }

    mutating func skip(_ count: Int) throws {
        _ = try take(count)
    }

    mutating func rest() -> [UInt8] {
        defer { position = bytes.endIndex }
        return Array(bytes[position...])
    }

    private mutating func take(_ count: Int) throws -> ArraySlice<UInt8> {
        guard bytes.endIndex - position >= count else { throw ProtocolError.malformedPayload }
        defer { position += count }
        return bytes[position..<position + count]
    }
}
