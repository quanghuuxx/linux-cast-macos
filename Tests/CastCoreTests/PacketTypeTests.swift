import XCTest
import CastCore

final class PacketTypeTests: XCTestCase {
    func testDirectionIsEncodedInHighBit() {
        let toPhone = PacketType.allCases.filter { $0.rawValue & 0x80 != 0 }
        XCTAssertEqual(toPhone.map(\.rawValue), Array(0x81...0x8A))

        let toMac = PacketType.allCases.filter { $0.rawValue & 0x80 == 0 }
        XCTAssertEqual(toMac.map(\.rawValue), Array(0x01...0x06))
    }
}
