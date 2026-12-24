import XCTest
import CastCore

final class AnnexBTests: XCTestCase {
    private let vps: [UInt8] = [0x40, 1, 0xA]
    private let sps: [UInt8] = [0x42, 1, 0xB]
    private let pps: [UInt8] = [0x44, 1, 0xC]
    private let long: [UInt8] = [0, 0, 0, 1]
    private let short: [UInt8] = [0, 0, 1]

    private func join(_ startCode: [UInt8], _ nals: [[UInt8]]) -> [UInt8] {
        nals.flatMap { startCode + $0 }
    }

    func testBothStartCodesAndTrailingZeros() {
        let bytes = join(long, [[0x02, 1, 5]]) + join(short, [[0x02, 1, 0, 0, 3, 6, 0, 0]])
        XCTAssertEqual(AnnexB.nalRanges(in: bytes).map { Array(bytes[$0]) }, [[0x02, 1, 5], [0x02, 1, 0, 0, 3, 6]])
    }

    func testNoNal() {
        for bytes in [[], [0], [0, 0, 1], [1, 2, 3, 4], long + long] as [[UInt8]] {
            XCTAssertEqual(AnnexB.nalRanges(in: bytes), [])
        }
    }

    func testBothSlicesStayInOneFrameWithoutParameterSets() {
        let frame = join(long, [vps, sps, pps, [0x26, 1, 0x80, 7], [0x26, 1, 0x10]])
        XCTAssertEqual(AnnexB.lengthPrefixed(frame), [0, 0, 0, 4, 0x26, 1, 0x80, 7, 0, 0, 0, 3, 0x26, 1, 0x10])
    }

    func testLengthIsBigEndian() {
        let nal: [UInt8] = [0x02, 1] + Array(repeating: 9, count: 256)
        XCTAssertEqual(Array(AnnexB.lengthPrefixed(long + nal).prefix(4)), [0, 0, 1, 2])
    }

    func testParameterSets() {
        let sets = HEVCParameterSets(annexB: join(long, [vps, sps, pps]))
        XCTAssertEqual(sets?.nals, [vps, sps, pps])
        XCTAssertEqual(sets, HEVCParameterSets(annexB: join(short, [vps, sps, pps])))
        XCTAssertNotEqual(sets, HEVCParameterSets(annexB: join(long, [vps, sps, pps + [1]])))
        XCTAssertNil(HEVCParameterSets(annexB: join(long, [vps, sps])))
    }
}
