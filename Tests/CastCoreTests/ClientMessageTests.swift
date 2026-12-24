import XCTest
import CastCore

/// Byte mong đợi viết tay theo docs/PLAN.md, mục 5.
final class ClientMessageTests: XCTestCase {
    private func check(_ message: ClientMessage, _ expected: [UInt8], line: UInt = #line) {
        XCTAssertEqual(message.encoded(), expected, line: line)
    }

    func testHello() {
        check(
            .hello(width: 1920, height: 1080, fps: 60, bitrate: 20_000_000, capabilities: [.clipboard]),
            [0x81, 0, 0, 0, 20, 0, 0, 0,
             0x4C, 0x43, 0x53, 0x54, 1, 0, 0x80, 0x07, 0x38, 0x04, 60, 0,
             0x00, 0x2D, 0x31, 0x01, 2, 0, 0, 0]
        )
    }

    func testInput() {
        check(.mouseMove(x: 1.5, y: -2), [0x82, 0, 0, 0, 8, 0, 0, 0, 0, 0, 0xC0, 0x3F, 0, 0, 0, 0xC0])
        check(.mouseButton(.right, down: true), [0x83, 0, 0, 0, 2, 0, 0, 0, 3, 1])
        check(.scroll(dx: 0, dy: 120), [0x84, 0, 0, 0, 8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0xF0, 0x42])
        check(.key(KeyEvent(code: 0x0102, down: false)), [0x85, 0, 0, 0, 3, 0, 0, 0, 2, 1, 0])
        check(.text("ế"), [0x86, 0, 0, 0, 3, 0, 0, 0, 0xE1, 0xBA, 0xBF])
    }

    func testControl() {
        check(.releaseAll, [0x87, 0, 0, 0, 0, 0, 0, 0])
        check(.requestKeyframe, [0x88, 0, 0, 0, 0, 0, 0, 0])
        check(.clipboard("ab"), [0x89, 0, 0, 0, 2, 0, 0, 0, 0x61, 0x62])
        check(.ping(token: 0x0807060504030201), [0x8A, 0, 0, 0, 8, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8])
    }
}
