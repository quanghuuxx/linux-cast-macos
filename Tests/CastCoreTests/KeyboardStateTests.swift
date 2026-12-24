import XCTest
import Carbon.HIToolbox
import CastCore

final class KeyboardStateTests: XCTestCase {
    private let cmdL = UInt16(kVK_Command), cmdR = UInt16(kVK_RightCommand)
    private let ctrlL = UInt16(kVK_Control), ctrlR = UInt16(kVK_RightControl)
    private let shiftL = UInt16(kVK_Shift), shiftR = UInt16(kVK_RightShift)

    private func down(_ code: UInt16) -> [KeyEvent] { [KeyEvent(code: code, down: true)] }
    private func up(_ code: UInt16) -> [KeyEvent] { [KeyEvent(code: code, down: false)] }

    func testKeyMapSamplesAgainstSystemConstants() {
        let samples: [(Int, UInt16)] = [
            (kVK_ANSI_A, 30), (kVK_ANSI_Z, 44), (kVK_ANSI_0, 11), (kVK_ANSI_Grave, 41), (kVK_Return, 28),
            (kVK_Delete, 14), (kVK_ForwardDelete, 111), (kVK_UpArrow, 103), (kVK_F12, 88), (kVK_RightOption, 100),
        ]
        for (mac, evdev) in samples {
            XCTAssertEqual(KeyMap.evdevCode(forMacKeyCode: UInt16(mac), command: .control), evdev)
        }
        XCTAssertNil(KeyMap.evdevCode(forMacKeyCode: UInt16(kVK_Function), command: .control))
    }

    func testRepeatAndUnknownKeysAreIgnored() {
        var state = KeyboardState()
        XCTAssertEqual(state.keyDown(0), down(30))
        XCTAssertEqual(state.keyDown(0), [])
        XCTAssertEqual(state.keyUp(0), up(30))
        XCTAssertEqual(state.keyUp(0), [])
        XCTAssertEqual(state.keyDown(UInt16(kVK_Function)), [])
    }

    func testCommandAndControlShareOneCodeOnBothSides() {
        for (cmd, ctrl, code) in [(cmdL, ctrlL, 29), (cmdR, ctrlR, 97)] as [(UInt16, UInt16, UInt16)] {
            var state = KeyboardState()
            XCTAssertEqual(state.keyDown(cmd), down(code))
            XCTAssertEqual(state.keyDown(ctrl), [])
            XCTAssertEqual(state.keyUp(cmd), [])
            XCTAssertEqual(state.keyUp(ctrl), up(code))
        }
    }

    func testChangingCommandMappingWhileHeldReleasesOriginalCode() {
        var state = KeyboardState()
        XCTAssertEqual(state.keyDown(cmdL), down(29))
        state.commandMapping = .super
        XCTAssertEqual(state.keyUp(cmdL), up(29))
        XCTAssertEqual(state.keyDown(cmdL), down(125))
    }

    func testBothShiftsAreTrackedSeparately() {
        let shift = UInt(1 << 17)
        var state = KeyboardState()
        XCTAssertEqual(state.flagsChanged(shiftL, modifierFlags: shift | 0x2), down(42))
        XCTAssertEqual(state.flagsChanged(shiftR, modifierFlags: shift | 0x6), down(54))
        XCTAssertEqual(state.flagsChanged(shiftL, modifierFlags: shift | 0x4), up(42))
        XCTAssertEqual(state.flagsChanged(shiftR, modifierFlags: 0), up(54))
    }

    func testCapsLockSendsPressAndReleaseOnEveryChange() {
        var state = KeyboardState()
        let caps = UInt16(kVK_CapsLock)
        XCTAssertEqual(state.flagsChanged(caps, modifierFlags: 1 << 16), down(58) + up(58))
        XCTAssertEqual(state.flagsChanged(caps, modifierFlags: 0), down(58) + up(58))
    }

    func testResetForgetsHeldKeys() {
        var state = KeyboardState()
        _ = state.keyDown(cmdL)
        state.reset()
        XCTAssertEqual(state.keyUp(cmdL), [])
        XCTAssertEqual(state.keyDown(cmdL), down(29))
    }
}
