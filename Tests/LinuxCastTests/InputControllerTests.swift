import AppKit
import CastCore
import XCTest
@testable import LinuxCast

final class InputControllerTests: XCTestCase {
    private var sent: [ClientMessage] = []
    private var input: InputController!

    override func setUp() {
        sent = []
        input = InputController(commandMapping: .control) { [unowned self] in sent.append($0) }
        input.isEnabled = true
        XCTAssertEqual(sent, [.releaseAll])
        sent = []
    }

    private func key(
        _ type: NSEvent.EventType, _ code: UInt16, _ characters: String = "", _ flags: UInt = 0
    ) throws -> NSEvent {
        try XCTUnwrap(NSEvent.keyEvent(
            with: type, location: .zero, modifierFlags: .init(rawValue: flags), timestamp: 0, windowNumber: 0,
            context: nil, characters: characters, charactersIgnoringModifiers: characters, isARepeat: false,
            keyCode: code))
    }

    private let command = NSEvent.ModifierFlags.command.rawValue | 0x8
    private let control = NSEvent.ModifierFlags.control.rawValue | 0x1

    func testCommandCIsSentAsControlC() throws {
        XCTAssertTrue(input.handleKey(try key(.flagsChanged, 55, "", command)))
        XCTAssertTrue(input.handleKey(try key(.keyDown, 8, "c", command)))
        XCTAssertTrue(input.handleKey(try key(.keyUp, 8, "c", command)))
        XCTAssertTrue(input.handleKey(try key(.flagsChanged, 55)))
        XCTAssertEqual(sent, [(29, true), (46, true), (46, false), (29, false)].map {
            .key(KeyEvent(code: $0.0, down: $0.1))
        })
    }

    func testReservedShortcutsStayInApp() throws {
        XCTAssertFalse(input.handleKey(try key(.keyDown, 12, "q", command)))
        XCTAssertFalse(input.handleKey(try key(.keyDown, 3, "f", command | control)))
        XCTAssertFalse(input.handleKey(try key(.keyDown, 3, "f", NSEvent.ModifierFlags.function.rawValue)))
        let shift = NSEvent.ModifierFlags.shift.rawValue | 0x2
        XCTAssertFalse(input.handleKey(try key(.keyDown, 34, "I", command | shift)))
        XCTAssertEqual(sent, [])
        XCTAssertTrue(input.handleKey(try key(.keyDown, 3, "f", command)))
        XCTAssertEqual(sent, [.key(KeyEvent(code: 33, down: true))])
    }

    func testReleaseAllForgetsKeysAndButtons() throws {
        _ = input.handleKey(try key(.keyDown, 0, "a"))
        input.press(.left, at: (1, 1))
        sent = []
        input.releaseAll()
        _ = input.handleKey(try key(.keyUp, 0, "a"))
        input.release(.left, at: (1, 1))
        XCTAssertEqual(sent, [.releaseAll])
    }

    func testNothingIsSentWhileDisabled() throws {
        input.isEnabled = false
        XCTAssertFalse(input.handleKey(try key(.keyDown, 0, "a")))
        input.move(to: (1, 1))
        input.press(.left, at: (1, 1))
        input.releaseAll()
        XCTAssertEqual(sent, [])
    }

    func testLatestPositionIsSentBeforeButton() {
        input.move(to: (1, 1))
        input.move(to: (2, 2))
        input.press(.left, at: (3, 3))
        input.release(.right, at: (4, 4))
        input.release(.left, at: (5, 5))
        XCTAssertEqual(sent, [
            .mouseMove(x: 1, y: 1),
            .mouseMove(x: 3, y: 3), .mouseButton(.left, down: true),
            .mouseMove(x: 5, y: 5), .mouseButton(.left, down: false),
        ])
    }

    func testLastMoveIsSentAfterDelay() {
        input.move(to: (1, 1))
        input.move(to: (2, 2))
        let done = expectation(description: "last position sent")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { done.fulfill() }
        wait(for: [done], timeout: 1)
        XCTAssertEqual(sent, [.mouseMove(x: 1, y: 1), .mouseMove(x: 2, y: 2)])
    }
}
