/// Một dòng của `adb devices -l`.
public struct AdbDevice: Equatable {
    public let serial: String
    /// `device` là dùng được; ngoài ra có `unauthorized`, `offline`...
    public let state: String
    public let isUSB: Bool
    public let model: String?

    public init(serial: String, state: String, isUSB: Bool, model: String?) {
        self.serial = serial
        self.state = state
        self.isUSB = isUSB
        self.model = model
    }

    public var displayName: String {
        model.map { "\($0) (\(serial))" } ?? serial
    }

    public static func parse(_ output: String) -> [AdbDevice] {
        output.split(whereSeparator: \.isNewline).compactMap { line in
            let fields = line.split(whereSeparator: \.isWhitespace)
            guard fields.count >= 2, !line.hasPrefix("*"), !line.hasPrefix("List of devices") else { return nil }
            let details = fields.dropFirst(2)
            return AdbDevice(
                serial: String(fields[0]),
                state: String(fields[1]),
                isUSB: details.contains { $0.hasPrefix("usb:") },
                model: details.first { $0.hasPrefix("model:") }
                    .map { $0.dropFirst("model:".count).replacingUnderscores() }
            )
        }
    }
}

private extension Substring {
    func replacingUnderscores() -> String {
        String(map { $0 == "_" ? " " : $0 })
    }
}

public enum AdbDeviceSelection: Equatable {
    case use(AdbDevice)
    case choose([AdbDevice])
    case unauthorized
    case offline
    case none

    /// Chỉ xét máy nối qua USB. Có nhiều máy thì ưu tiên `preferred` (serial đang dùng hoặc đã chọn).
    public init(devices: [AdbDevice], preferred: String?) {
        let usb = devices.filter(\.isUSB)
        let ready = usb.filter { $0.state == "device" }
        if let device = ready.first(where: { $0.serial == preferred }) {
            self = .use(device)
        } else if ready.count == 1 {
            self = .use(ready[0])
        } else if !ready.isEmpty {
            self = .choose(ready)
        } else if usb.contains(where: { $0.state == "unauthorized" || $0.state == "authorizing" }) {
            self = .unauthorized
        } else {
            self = usb.isEmpty ? .none : .offline
        }
    }
}
