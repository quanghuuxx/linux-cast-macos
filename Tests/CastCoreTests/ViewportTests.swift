import XCTest
import CastCore

final class ViewportTests: XCTestCase {
    private let hd = CGSize(width: 1920, height: 1080)

    private func check(_ viewport: Viewport, _ point: CGPoint, _ x: Float, _ y: Float, line: UInt = #line) {
        let remote = viewport.remotePoint(from: point)
        XCTAssertEqual(remote.x, x, accuracy: 0.01, line: line)
        XCTAssertEqual(remote.y, y, accuracy: 0.01, line: line)
    }

    func testFitWithBarsAboveAndBelow() throws {
        let v = try XCTUnwrap(Viewport(
            viewSize: CGSize(width: 960, height: 740), videoSize: hd, backingScale: 2, mode: .fit))
        XCTAssertEqual(v.contentRect, CGRect(x: 0, y: 100, width: 960, height: 540))
        check(v, CGPoint(x: 0, y: 640), 0, 0)
        check(v, CGPoint(x: 480, y: 370), 960, 540)
        check(v, CGPoint(x: 240, y: 505), 480, 270)
    }

    func testFitWithBarsOnSidesClampsOutsidePoints() throws {
        let v = try XCTUnwrap(Viewport(
            viewSize: CGSize(width: 1160, height: 540), videoSize: hd, backingScale: 2, mode: .fit))
        XCTAssertEqual(v.contentRect, CGRect(x: 100, y: 0, width: 960, height: 540))
        check(v, CGPoint(x: 10, y: 900), 0, 0)
        check(v, CGPoint(x: 1150, y: -5), 1919, 1079)
    }

    func testActualPixelsOnRetinaAndCropping() throws {
        let retina = try XCTUnwrap(Viewport(
            viewSize: CGSize(width: 1000, height: 600), videoSize: hd, backingScale: 2, mode: .actualPixels))
        XCTAssertEqual(retina.contentRect, CGRect(x: 20, y: 30, width: 960, height: 540))

        let cropped = try XCTUnwrap(Viewport(
            viewSize: CGSize(width: 1000, height: 600), videoSize: hd, backingScale: 1, mode: .actualPixels))
        XCTAssertEqual(cropped.contentRect, CGRect(x: -460, y: -240, width: 1920, height: 1080))
        check(cropped, CGPoint(x: 0, y: 600), 460, 240)
    }

    func testActualPixelsOriginIsOnPixelBoundary() throws {
        let v = try XCTUnwrap(Viewport(
            viewSize: CGSize(width: 1000.5, height: 601), videoSize: hd, backingScale: 2, mode: .actualPixels))
        XCTAssertEqual(v.contentRect.origin, CGPoint(x: 20, y: 30.5))
    }

    func testEmptySizeHasNoViewport() {
        XCTAssertNil(Viewport(viewSize: .zero, videoSize: hd, backingScale: 2, mode: .fit))
        XCTAssertNil(Viewport(viewSize: hd, videoSize: .zero, backingScale: 2, mode: .fit))
    }
}
