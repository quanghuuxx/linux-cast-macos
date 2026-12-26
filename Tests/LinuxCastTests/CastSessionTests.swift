import CastCore
import XCTest
@testable import LinuxCast

/// Chạy `CastSession` thật với một máy chủ TCP nhỏ ngay trong test.
final class CastSessionTests: XCTestCase {
    func testChangingResolutionReconnectsWithoutReportingAnError() throws {
        let listener = socket(AF_INET, SOCK_STREAM, 0)
        var timeout = timeval(tv_sec: 5, tv_usec: 0)
        setsockopt(listener, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        withUnsafeMutablePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                XCTAssertEqual(Darwin.bind(listener, $0, length), 0)
                XCTAssertEqual(getsockname(listener, $0, &length), 0)
            }
        }
        XCTAssertEqual(listen(listener, 1), 0)

        let stats = StatsRecorder()
        let session = CastSession(
            tunnel: DirectTunnel(endpoint: Endpoint(host: "127.0.0.1", port: address.sin_port.byteSwapped)),
            renderer: try VideoRenderer(stats: stats), stats: stats, resolution: .fullHD)
        var sizes: [CGSize] = []
        var streaming = expectation(description: "1080p")
        session.onStatus = { status in
            switch status {
            case .connecting: break
            case let .streaming(size, _):
                sizes.append(size)
                streaming.fulfill()
            case let .retrying(error, _): XCTFail("unexpected error: \(error)")
            }
        }
        session.start()

        let first = try acceptAndAcknowledge(listener)
        wait(for: [streaming], timeout: 5)
        streaming = expectation(description: "1440p")
        session.setResolution(.fullHD) // không đổi gì thì không được kết nối lại
        session.setResolution(.quadHD)
        let second = try acceptAndAcknowledge(listener)
        wait(for: [streaming], timeout: 5)
        XCTAssertEqual(sizes, [CGSize(width: 1920, height: 1080), CGSize(width: 2304, height: 1440)])

        // Điện thoại biến mất đúng lúc đổi độ phân giải thì vẫn phải báo lỗi.
        let failed = expectation(description: "error")
        failed.assertForOverFulfill = false
        session.onStatus = { if case .retrying = $0 { failed.fulfill() } }
        close(listener)
        session.setResolution(.fullHD)
        wait(for: [failed], timeout: 5)

        session.onStatus = nil
        session.stop()
        close(first)
        close(second)
    }

    /// Nhận HELLO rồi trả HELLO_ACK với đúng kích thước được xin.
    private func acceptAndAcknowledge(_ listener: Int32) throws -> Int32 {
        let client = accept(listener, nil, nil)
        guard client >= 0 else { throw POSIXError(.ETIMEDOUT) }
        var hello = [UInt8](repeating: 0, count: 28)
        XCTAssertEqual(recv(client, &hello, hello.count, MSG_WAITALL), hello.count)
        XCTAssertEqual(hello[0], 0x81)
        let size = hello[14..<18]
        let ack: [UInt8] = [0x01, 0, 0, 0, 16, 0, 0, 0, 1, 0] + size + [60, 0, 1, 0, 0, 0, 0, 0, 0, 0]
        XCTAssertEqual(send(client, ack, ack.count, 0), ack.count)
        return client
    }
}
