import CastCore
import VideoToolbox

struct VideoDecoderError: Error {
    let status: OSStatus
}

/// Giải mã HEVC bằng phần cứng. Mỗi lần gọi chỉ trả về khi khung đã giải mã xong.
final class VideoDecoder {
    private let format: CMVideoFormatDescription
    private let session: VTDecompressionSession

    init(parameterSets: HEVCParameterSets) throws {
        format = try Self.makeFormat(parameterSets)

        let decoder = [kVTVideoDecoderSpecification_RequireHardwareAcceleratedVideoDecoder: true]
        let output: [CFString: Any] = [
            kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
            kCVPixelBufferMetalCompatibilityKey: true,
        ]
        var session: VTDecompressionSession?
        try Self.check(VTDecompressionSessionCreate(
            allocator: nil, formatDescription: format, decoderSpecification: decoder as CFDictionary,
            imageBufferAttributes: output as CFDictionary, outputCallback: nil, decompressionSessionOut: &session
        ))
        self.session = session!
        VTSessionSetProperty(self.session, key: kVTDecompressionPropertyKey_RealTime, value: kCFBooleanTrue)
    }

    deinit { VTDecompressionSessionInvalidate(session) }

    /// `annexB` là một khung hoàn chỉnh, gồm mọi lát của nó.
    func decode(annexB: [UInt8]) throws -> CVPixelBuffer {
        let sample = try makeSample(AnnexB.lengthPrefixed(annexB))
        var result = VideoDecoderError(status: kVTVideoDecoderBadDataErr)
        var image: CVPixelBuffer?
        // Không bật giải mã bất đồng bộ nên khối này chạy xong trước khi hàm trả về.
        try Self.check(VTDecompressionSessionDecodeFrame(
            session, sampleBuffer: sample, flags: [], infoFlagsOut: nil
        ) { status, _, buffer, _, _ in
            if status != noErr { result = VideoDecoderError(status: status) }
            image = status == noErr ? buffer : nil
        })
        guard let image else { throw result }
        return image
    }

    private func makeSample(_ data: [UInt8]) throws -> CMSampleBuffer {
        guard !data.isEmpty else { throw VideoDecoderError(status: kVTVideoDecoderBadDataErr) }
        var block: CMBlockBuffer?
        try Self.check(CMBlockBufferCreateWithMemoryBlock(
            allocator: nil, memoryBlock: nil, blockLength: data.count, blockAllocator: nil, customBlockSource: nil,
            offsetToData: 0, dataLength: data.count, flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &block
        ))
        try Self.check(CMBlockBufferReplaceDataBytes(
            with: data, blockBuffer: block!, offsetIntoDestination: 0, dataLength: data.count
        ))
        var sample: CMSampleBuffer?
        var size = data.count
        try Self.check(CMSampleBufferCreateReady(
            allocator: nil, dataBuffer: block, formatDescription: format, sampleCount: 1,
            sampleTimingEntryCount: 0, sampleTimingArray: nil,
            sampleSizeEntryCount: 1, sampleSizeArray: &size, sampleBufferOut: &sample
        ))
        return sample!
    }

    private static func makeFormat(_ sets: HEVCParameterSets) throws -> CMVideoFormatDescription {
        // Gộp vào một vùng nhớ liền để mọi con trỏ cùng hợp lệ trong lúc gọi.
        let joined = Array(sets.nals.joined())
        var format: CMVideoFormatDescription?
        try joined.withUnsafeBufferPointer { buffer in
            var offset = 0
            let pointers = sets.nals.map { nal -> UnsafePointer<UInt8> in
                defer { offset += nal.count }
                return buffer.baseAddress! + offset
            }
            try check(CMVideoFormatDescriptionCreateFromHEVCParameterSets(
                allocator: nil, parameterSetCount: pointers.count, parameterSetPointers: pointers,
                parameterSetSizes: sets.nals.map(\.count), nalUnitHeaderLength: 4, extensions: nil,
                formatDescriptionOut: &format
            ))
        }
        return format!
    }

    private static func check(_ status: OSStatus) throws {
        guard status == noErr else { throw VideoDecoderError(status: status) }
    }
}
