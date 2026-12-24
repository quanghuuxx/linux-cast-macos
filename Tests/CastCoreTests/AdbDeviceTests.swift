import XCTest
import CastCore

final class AdbDeviceTests: XCTestCase {
    private let pixel = "39061FDJH00CK4 device usb:1-1 product:shiba model:Pixel_8 device:shiba transport_id:3"
    private let galaxy = "R5CT device usb:34603008X product:b0q model:SM_S908B device:b0q transport_id:4"

    private func select(_ lines: [String], preferred: String? = nil) -> AdbDeviceSelection {
        AdbDeviceSelection(devices: AdbDevice.parse(lines.joined(separator: "\n")), preferred: preferred)
    }

    func testParse() {
        let devices = AdbDevice.parse("""
        * daemon not running; starting now at tcp:5037
        * daemon started successfully
        List of devices attached
        \(pixel)
        emulator-5554          device product:sdk model:sdk_gphone64 transport_id:1
        ABC\tunauthorized usb:1-2 transport_id:5

        """)
        XCTAssertEqual(devices, [
            AdbDevice(serial: "39061FDJH00CK4", state: "device", isUSB: true, model: "Pixel 8"),
            AdbDevice(serial: "emulator-5554", state: "device", isUSB: false, model: "sdk gphone64"),
            AdbDevice(serial: "ABC", state: "unauthorized", isUSB: true, model: nil),
        ])
        XCTAssertEqual(devices[0].displayName, "Pixel 8 (39061FDJH00CK4)")
        XCTAssertEqual(devices[2].displayName, "ABC")
    }

    func testSelection() {
        let (first, second) = (AdbDevice.parse(pixel)[0], AdbDevice.parse(galaxy)[0])
        XCTAssertEqual(select([]), .none)
        XCTAssertEqual(select(["emulator-5554 device model:x", "10.0.0.2:5555 device model:y"]), .none)
        XCTAssertEqual(select(["A unauthorized usb:1"]), .unauthorized)
        XCTAssertEqual(select(["A offline usb:1"]), .offline)
        XCTAssertEqual(select([pixel, "A unauthorized usb:1"]), .use(first))
        XCTAssertEqual(select([pixel, galaxy]), .choose([first, second]))
        XCTAssertEqual(select([pixel, galaxy], preferred: "R5CT"), .use(second))
        XCTAssertEqual(select([pixel], preferred: "R5CT"), .use(first))
    }
}
