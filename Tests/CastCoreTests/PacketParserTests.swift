import XCTest
import CastCore

final class PacketParserTests: XCTestCase {
    private func packet(_ type: UInt8, flags: UInt8 = 0, _ payload: [UInt8]) -> [UInt8] {
        let n = payload.count
        return [type, flags, 0, 0, UInt8(n & 0xFF), UInt8(n >> 8 & 0xFF), UInt8(n >> 16 & 0xFF), UInt8(n >> 24)] + payload
    }

    private func parseAll(_ bytes: [UInt8]) throws -> [ServerMessage] {
        var parser = PacketParser()
        parser.append(bytes)
        var messages: [ServerMessage] = []
        while let message = try parser.next() { messages.append(message) }
        return messages
    }

    private var stream: [UInt8] {
        [
            packet(0x01, [1, 0, 0x80, 0x07, 0x38, 0x04, 60, 0, 1, 0, 0, 0, 2, 0, 0, 0]),
            packet(0x02, [0, 0, 1, 0x40]),
            packet(0x7E, [9, 9, 9]),
            packet(0x03, flags: 1, [1, 2, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0xAA, 0xBB]),
            packet(0x04, [1, 0, 1, 0, 3, 0, 4, 0, 10, 20, 30, 255]),
            packet(0x05, Array("chào".utf8)),
            packet(0x06, [1, 2, 3, 4, 5, 6, 7, 8]),
        ].flatMap { $0 }
    }

    private var expected: [ServerMessage] {
        get throws {
            let messages = try parseAll(stream)
            XCTAssertEqual(messages.count, 6)
            return messages
        }
    }

    func testDecodesEveryTypeAndSkipsUnknown() throws {
        let messages = try expected
        guard case let .helloAck(ack) = messages[0] else { return XCTFail("expected HELLO_ACK") }
        XCTAssertEqual(ack.version, 1)
        XCTAssertEqual(ack.width, 1920)
        XCTAssertEqual(ack.height, 1080)
        XCTAssertEqual(ack.fps, 60)
        XCTAssertEqual(ack.codec, HelloAck.codecHEVC)
        XCTAssertEqual(ack.capabilities, .clipboard)

        XCTAssertEqual(messages[1], .videoConfig([0, 0, 1, 0x40]))

        guard case let .videoFrame(frame) = messages[2] else { return XCTFail("expected VIDEO_FRAME") }
        XCTAssertTrue(frame.isKeyframe)
        XCTAssertEqual(frame.ptsMicroseconds, 0x0201)
        XCTAssertEqual(frame.sequence, 7)
        XCTAssertEqual(frame.annexB, [0xAA, 0xBB])

        guard case let .cursorShape(cursor) = messages[3] else { return XCTFail("expected CURSOR_SHAPE") }
        XCTAssertEqual([cursor.width, cursor.height, cursor.hotX, cursor.hotY], [1, 1, 3, 4])
        XCTAssertEqual(cursor.pixels, [10, 20, 30, 255])

        XCTAssertEqual(messages[4], .clipboard("chào"))
        XCTAssertEqual(messages[5], .pong(token: 0x0807060504030201))
    }

    func testAnyChunkSizeGivesSameMessages() throws {
        let expected = try expected
        for size in [1, 2, 3, 7, 8, 9, 31] {
            var parser = PacketParser()
            var messages: [ServerMessage] = []
            for start in stride(from: 0, to: stream.count, by: size) {
                parser.append(stream[start..<min(start + size, stream.count)])
                while let message = try parser.next() { messages.append(message) }
            }
            XCTAssertEqual(messages, expected, "\(size)-byte chunks")
        }
    }

    func testPayloadLimit() throws {
        var parser = PacketParser()
        parser.append([0x03, 0, 0, 0, 0, 0, 0, 1]) // đúng 16 MiB: chờ thêm dữ liệu
        XCTAssertNil(try parser.next())

        XCTAssertThrowsError(try parseAll([0x03, 0, 0, 0, 1, 0, 0, 1])) {
            XCTAssertEqual($0 as? ProtocolError, .payloadTooLarge(16 * 1024 * 1024 + 1))
        }
    }

    func testTruncatedPayloadThrows() {
        for bad in [packet(0x01, [1, 0]), packet(0x03, [0]), packet(0x04, [2, 0, 2, 0, 0, 0, 0, 0, 1]), packet(0x06, [])] {
            XCTAssertThrowsError(try parseAll(bad)) {
                XCTAssertEqual($0 as? ProtocolError, .malformedPayload)
            }
        }
    }
}
