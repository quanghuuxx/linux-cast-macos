/// Tách luồng HEVC Annex B và đổi sang dạng VideoToolbox cần.
public enum AnnexB {
    /// Vị trí từng NAL, không gồm mã bắt đầu. Nhận cả `00 00 01` và `00 00 00 01`.
    public static func nalRanges(in bytes: [UInt8]) -> [Range<Int>] {
        bytes.withUnsafeBufferPointer { buffer in
            var ranges: [Range<Int>] = []
            var nalStart: Int?

            // NAL không bao giờ kết thúc bằng 0, nên số 0 ở cuối thuộc về mã bắt đầu kế tiếp.
            func close(at end: Int) {
                guard let start = nalStart else { return }
                var end = end
                while end > start, buffer[end - 1] == 0 { end -= 1 }
                if end > start { ranges.append(start..<end) }
            }

            var i = 0
            while i + 2 < buffer.count {
                if buffer[i + 2] > 1 {
                    i += 3
                } else if buffer[i] == 0, buffer[i + 1] == 0, buffer[i + 2] == 1 {
                    close(at: i)
                    i += 3
                    nalStart = i
                } else {
                    i += 1
                }
            }
            close(at: buffer.count)
            return ranges
        }
    }

    /// Mỗi NAL của khung kèm độ dài 4 byte big-endian; bỏ VPS, SPS, PPS.
    public static func lengthPrefixed(_ bytes: [UInt8]) -> [UInt8] {
        var output: [UInt8] = []
        output.reserveCapacity(bytes.count + 16)
        for range in nalRanges(in: bytes) where !HEVCParameterSets.contains(nalType(bytes[range.lowerBound])) {
            withUnsafeBytes(of: UInt32(range.count).bigEndian) { output.append(contentsOf: $0) }
            output.append(contentsOf: bytes[range])
        }
        return output
    }

    static func nalType(_ firstByte: UInt8) -> UInt8 {
        (firstByte >> 1) & 0x3F
    }
}

/// VPS, SPS, PPS của luồng. So sánh bằng `==` để biết có cần tạo lại bộ giải mã.
public struct HEVCParameterSets: Equatable {
    private static let types: ClosedRange<UInt8> = 32...34

    /// Các NAL theo thứ tự nhận, không gồm mã bắt đầu.
    public let nals: [[UInt8]]

    /// Trả về nil khi thiếu một trong ba loại.
    public init?(annexB bytes: [UInt8]) {
        let nals = AnnexB.nalRanges(in: bytes)
            .map { Array(bytes[$0]) }
            .filter { Self.contains(AnnexB.nalType($0[0])) }
        guard Set(nals.map { AnnexB.nalType($0[0]) }).count == Self.types.count else { return nil }
        self.nals = nals
    }

    static func contains(_ nalType: UInt8) -> Bool {
        types.contains(nalType)
    }
}
