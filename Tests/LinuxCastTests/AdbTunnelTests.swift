import CastCore
import XCTest
@testable import LinuxCast

/// Dùng script giả thay cho adb; mỗi lần gọi được ghi vào `calls`.
final class AdbTunnelTests: XCTestCase {
    private var folder: URL!
    private var adb: String { folder.appendingPathComponent("adb").path }

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: folder)
    }

    private func makeTunnel(devices: String, forward: String = "echo 40123") throws -> AdbTunnel {
        let script = """
        #!/bin/sh
        echo "$@" >> '\(folder.path)/calls'
        case "$*" in
        "devices -l") printf 'List of devices attached\\n\(devices)\\n' ;;
        *"forward tcp:0 localabstract:linux-cast") \(forward) ;;
        esac
        """
        try script.write(toFile: adb, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: adb)
        return AdbTunnel(searchPaths: { ["/khong/ton/tai", self.adb] })
    }

    private func calls() throws -> [String] {
        try String(contentsOfFile: folder.path + "/calls", encoding: .utf8).split(separator: "\n").map(String.init)
    }

    private func assertOpenFails(_ tunnel: AdbTunnel, _ expected: AdbError, line: UInt = #line) {
        XCTAssertThrowsError(try tunnel.open(), line: line) { XCTAssertEqual($0 as? AdbError, expected, line: line) }
    }

    func testForwardsAndRemovesOnlyItsOwnPort() throws {
        let tunnel = try makeTunnel(devices: "ABC device usb:1 model:X")
        XCTAssertEqual(try tunnel.open(), Endpoint(host: "127.0.0.1", port: 40123))
        tunnel.close()
        tunnel.close()
        XCTAssertEqual(try calls(), [
            "devices -l",
            "-s ABC forward tcp:0 localabstract:linux-cast",
            "-s ABC forward --remove tcp:40123",
        ])
    }

    func testProblemsAreReported() throws {
        assertOpenFails(AdbTunnel(searchPaths: { ["/khong/ton/tai"] }), .notFound)
        assertOpenFails(try makeTunnel(devices: ""), .noDevice)
        assertOpenFails(try makeTunnel(devices: "ABC unauthorized usb:1"), .unauthorized)
        assertOpenFails(
            try makeTunnel(devices: "ABC device usb:1", forward: "echo 'adb: hỏng' >&2; exit 1"),
            .commandFailed("adb: hỏng"))
    }

    func testChoosingBetweenTwoPhones() throws {
        let tunnel = try makeTunnel(devices: "ABC device usb:1\\nDEF device usb:2")
        assertOpenFails(tunnel, .needsChoice([
            AdbDevice(serial: "ABC", state: "device", isUSB: true, model: nil),
            AdbDevice(serial: "DEF", state: "device", isUSB: true, model: nil),
        ]))
        tunnel.choose(serial: "DEF")
        _ = try tunnel.open()
        XCTAssertEqual(try calls().last, "-s DEF forward tcp:0 localabstract:linux-cast")
    }
}
