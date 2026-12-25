import AppKit
import CastCore
import XCTest
@testable import LinuxCast

/// Dùng pasteboard riêng, không đụng clipboard thật của máy.
final class ClipboardControllerTests: XCTestCase {
    private var pasteboard: NSPasteboard!
    private var sent: [ClientMessage] = []
    private var clipboard: ClipboardController!

    override func setUp() {
        pasteboard = .withUniqueName()
        sent = []
        clipboard = ClipboardController(pasteboard: pasteboard) { [unowned self] in sent.append($0) }
        clipboard.isEnabled = true
    }

    override func tearDown() {
        pasteboard.releaseGlobally()
    }

    private func copy(_ text: String, marker: String? = nil) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        if let marker { pasteboard.setString("", forType: .init(marker)) }
    }

    func testSendsOnlyWhenChanged() {
        copy("một")
        clipboard.sendIfChanged()
        clipboard.sendIfChanged()
        copy("hai")
        clipboard.sendIfChanged()
        XCTAssertEqual(sent, [.clipboard("một"), .clipboard("hai")])
    }

    func testReceivedTextIsNotSentBack() {
        clipboard.receive("từ Linux")
        XCTAssertEqual(pasteboard.string(forType: .string), "từ Linux")
        clipboard.sendIfChanged()
        XCTAssertEqual(sent, [])
    }

    func testReceivingSameTextKeepsFormatting() {
        copy("chữ")
        pasteboard.setString("<b>chữ</b>", forType: .html)
        clipboard.receive("chữ")
        XCTAssertEqual(pasteboard.string(forType: .html), "<b>chữ</b>")
    }

    func testPasswordsEmptyAndOversizedTextStayOnMac() {
        copy("mật khẩu", marker: "org.nspasteboard.ConcealedType")
        clipboard.sendIfChanged()
        copy("tạm", marker: "org.nspasteboard.TransientType")
        clipboard.sendIfChanged()
        copy("")
        clipboard.sendIfChanged()
        copy(String(repeating: "a", count: ProtocolLimits.maxClipboard + 1))
        clipboard.sendIfChanged()
        XCTAssertEqual(sent, [])

        let largest = String(repeating: "a", count: ProtocolLimits.maxClipboard)
        copy(largest)
        clipboard.sendIfChanged()
        XCTAssertEqual(sent, [.clipboard(largest)])
    }

    func testDisabledDoesNothingAndReconnectSendsAgain() {
        copy("một")
        clipboard.sendIfChanged()
        clipboard.isEnabled = false
        clipboard.sendIfChanged()
        clipboard.receive("từ Linux")
        XCTAssertEqual(pasteboard.string(forType: .string), "một")
        clipboard.isEnabled = true
        clipboard.sendIfChanged()
        XCTAssertEqual(sent, [.clipboard("một"), .clipboard("một")])
    }
}
