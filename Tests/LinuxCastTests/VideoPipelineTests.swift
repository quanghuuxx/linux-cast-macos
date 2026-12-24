import CastCore
import Metal
import XCTest
@testable import LinuxCast

/// Giải mã và vẽ thật bằng phần cứng của máy.
/// `colors-bt601.h265`: 640x256, 5 cột đỏ, xanh lá, xanh dương, trắng, đen; 2 lát mỗi khung.
final class VideoPipelineTests: XCTestCase {
    private func loadFixture() throws -> [UInt8] {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/colors-bt601", withExtension: "h265"))
        return [UInt8](try Data(contentsOf: url))
    }

    /// Khung đầu tiên của file, gồm cả hai lát.
    private func firstFrame(_ stream: [UInt8]) -> [UInt8] {
        let slices = AnnexB.nalRanges(in: stream).filter { (stream[$0.lowerBound] >> 1) & 0x3F < 32 }
        return slices.prefix(2).flatMap { [0, 0, 0, 1] + stream[$0] }
    }

    func testColorsAreWithinThreeLevels() throws {
        let stream = try loadFixture()
        let decoder = try VideoDecoder(parameterSets: XCTUnwrap(HEVCParameterSets(annexB: stream)))
        let frame = try decoder.decode(annexB: firstFrame(stream))
        XCTAssertEqual(CVPixelBufferGetWidth(frame), 640)
        XCTAssertEqual(CVPixelBufferGetHeight(frame), 256)

        // Cửa sổ cao gấp đôi hình: viền đen 128 pixel ở trên và dưới.
        let renderer = try VideoRenderer(stats: StatsRecorder())
        let device = try XCTUnwrap(renderer.layer.device)
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm, width: 640, height: 512, mipmapped: false)
        descriptor.usage = .renderTarget
        descriptor.storageMode = .managed
        let target = try XCTUnwrap(device.makeTexture(descriptor: descriptor))
        let commands = try XCTUnwrap(device.makeCommandQueue()?.makeCommandBuffer())
        renderer.encode(
            frame, to: target, viewSize: CGSize(width: 320, height: 256), backingScale: 2, mode: .fit,
            commands: commands)
        let blit = try XCTUnwrap(commands.makeBlitCommandEncoder())
        blit.synchronize(resource: target)
        blit.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()

        func pixel(_ x: Int, _ y: Int) -> [Int] {
            var bgra = [UInt8](repeating: 0, count: 4)
            target.getBytes(&bgra, bytesPerRow: 4, from: MTLRegionMake2D(x, y, 1, 1), mipmapLevel: 0)
            return [Int(bgra[2]), Int(bgra[1]), Int(bgra[0])]
        }

        let colors = [[255, 0, 0], [0, 255, 0], [0, 0, 255], [255, 255, 255], [0, 0, 0]]
        for (column, expected) in colors.enumerated() {
            for y in [140, 370] { // một điểm trong mỗi lát
                let actual = pixel(column * 128 + 64, y)
                for (a, e) in zip(actual, expected) {
                    XCTAssertLessThanOrEqual(abs(a - e), 3, "column \(column), y \(y): \(actual), expected \(expected)")
                }
            }
        }
        XCTAssertEqual(pixel(64, 100), [0, 0, 0])
        XCTAssertEqual(pixel(64, 410), [0, 0, 0])
    }

    func testCorruptFrameThrows() throws {
        let decoder = try VideoDecoder(parameterSets: XCTUnwrap(HEVCParameterSets(annexB: loadFixture())))
        XCTAssertThrowsError(try decoder.decode(annexB: []))
        XCTAssertThrowsError(try decoder.decode(annexB: [0, 0, 0, 1, 0x26, 1, 0xFF, 0xFF, 0xFF, 0xFF]))
    }

    func testEndpointArgument() {
        let endpoint = Endpoint(arguments: ["app", "--connect", "127.0.0.1:9999"])
        XCTAssertEqual(endpoint?.host, "127.0.0.1")
        XCTAssertEqual(endpoint?.port, 9999)
        for value in ["127.0.0.1", ":9999", "host:", "host:70000"] {
            XCTAssertNil(Endpoint(arguments: ["app", "--connect", value]))
        }
        XCTAssertNil(Endpoint(arguments: ["app", "--connect"]))
    }
}
