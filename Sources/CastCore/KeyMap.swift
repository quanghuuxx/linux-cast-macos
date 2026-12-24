public enum CommandKeyMapping {
    case control
    case `super`
}

/// Đổi mã phím vật lý của macOS sang mã evdev của Linux.
public enum KeyMap {
    static let capsLock: UInt16 = 57

    public static func evdevCode(forMacKeyCode code: UInt16, command: CommandKeyMapping) -> UInt16? {
        switch code {
        case 55: return command == .control ? 29 : 125
        case 54: return command == .control ? 97 : 126
        default: return table[code]
        }
    }

    private static let table: [UInt16: UInt16] = [
        // A–Z
        0: 30, 11: 48, 8: 46, 2: 32, 14: 18, 3: 33, 5: 34, 4: 35, 34: 23, 38: 36, 40: 37, 37: 38, 46: 50,
        45: 49, 31: 24, 35: 25, 12: 16, 15: 19, 1: 31, 17: 20, 32: 22, 9: 47, 13: 17, 7: 45, 16: 21, 6: 44,
        // 1–9, 0
        18: 2, 19: 3, 20: 4, 21: 5, 23: 6, 22: 7, 26: 8, 28: 9, 25: 10, 29: 11,
        // - = [ ] \ ; ' ` , . /
        27: 12, 24: 13, 33: 26, 30: 27, 42: 43, 41: 39, 39: 40, 50: 41, 43: 51, 47: 52, 44: 53,
        // Return, Tab, Space, Backspace, Esc, Delete, Caps Lock
        36: 28, 48: 15, 49: 57, 51: 14, 53: 1, 117: 111, 57: 58,
        // Shift, Ctrl, Option (trái, phải)
        56: 42, 60: 54, 59: 29, 62: 97, 58: 56, 61: 100,
        // Trái, phải, xuống, lên, Home, End, PageUp, PageDown
        123: 105, 124: 106, 125: 108, 126: 103, 115: 102, 119: 107, 116: 104, 121: 109,
        // F1–F12
        122: 59, 120: 60, 99: 61, 118: 62, 96: 63, 97: 64, 98: 65, 100: 66, 101: 67, 109: 68, 103: 87, 111: 88,
    ]
}
