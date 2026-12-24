/// Mã gói của giao thức phiên bản 1 (docs/PLAN.md, mục 5).
public enum PacketType: UInt8, CaseIterable {
    // Mac → điện thoại
    case hello = 0x81
    case mouseMove = 0x82
    case mouseButton = 0x83
    case scroll = 0x84
    case key = 0x85
    case text = 0x86
    case releaseAll = 0x87
    case requestKeyframe = 0x88
    case clipboardToPhone = 0x89
    case ping = 0x8A

    // Điện thoại → Mac
    case helloAck = 0x01
    case videoConfig = 0x02
    case videoFrame = 0x03
    case cursorShape = 0x04
    case clipboardToMac = 0x05
    case pong = 0x06
}
