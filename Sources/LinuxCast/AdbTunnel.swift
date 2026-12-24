import CastCore
import Foundation

/// Cách lấy địa chỉ để kết nối. `open` được gọi lại trước mỗi lần thử, `close` sau khi kết nối đó kết thúc.
protocol Tunnel: AnyObject {
    func open() throws -> Endpoint
    func close()
}

/// Kết nối thẳng tới `--connect HOST:PORT`.
final class DirectTunnel: Tunnel {
    private let endpoint: Endpoint

    init(endpoint: Endpoint) { self.endpoint = endpoint }

    func open() -> Endpoint { endpoint }
    func close() {}
}

enum AdbError: LocalizedError, Equatable {
    case notFound
    case noDevice
    case unauthorized
    case offline
    case needsChoice([AdbDevice])
    case commandFailed(String)

    var errorDescription: String? {
        switch self {
        case .notFound:
            return "adb was not found.\nInstall it with Homebrew: brew install --cask android-platform-tools\nor choose an existing adb file."
        case .noDevice:
            return "No phone found.\nConnect the USB cable and turn on USB debugging on the phone."
        case .unauthorized:
            return "Allow USB debugging on the phone."
        case .offline:
            return "The phone is not ready. Try unplugging and reconnecting the cable."
        case .needsChoice:
            return "More than one phone is connected. Choose one:"
        case let .commandFailed(message):
            return "adb error: \(message)"
        }
    }
}

/// Nối tới điện thoại qua `adb forward`.
final class AdbTunnel: Tunnel {
    static let pathKey = "adbPath"
    static let defaultPaths = [
        "/opt/homebrew/bin/adb",
        "/usr/local/bin/adb",
        NSHomeDirectory() + "/Library/Android/sdk/platform-tools/adb",
    ]

    /// Các nơi tìm adb, theo thứ tự ưu tiên. Đọc lại mỗi lần vì người dùng có thể vừa chọn file.
    private let searchPaths: () -> [String]
    private let lock = NSLock()
    private var preferredSerial: String? // chỉ dùng khi giữ `lock`
    private var forward: (adb: String, serial: String, port: UInt16)? // chỉ dùng trên luồng mạng

    init(searchPaths: @escaping () -> [String] = {
        [UserDefaults.standard.string(forKey: pathKey)].compactMap { $0 } + defaultPaths
    }) {
        self.searchPaths = searchPaths
    }

    func choose(serial: String) {
        lock.withLock { preferredSerial = serial }
    }

    func open() throws -> Endpoint {
        guard let adb = searchPaths().first(where: FileManager.default.isExecutableFile) else {
            throw AdbError.notFound
        }
        let devices = AdbDevice.parse(try Self.run(adb, ["devices", "-l"]))
        let device: AdbDevice
        switch AdbDeviceSelection(devices: devices, preferred: lock.withLock { preferredSerial }) {
        case let .use(selected): device = selected
        case let .choose(devices): throw AdbError.needsChoice(devices)
        case .unauthorized: throw AdbError.unauthorized
        case .offline: throw AdbError.offline
        case .none: throw AdbError.noDevice
        }
        // Nhớ máy đang dùng, để cắm thêm máy khác không làm phải chọn lại.
        lock.withLock { if preferredSerial == nil { preferredSerial = device.serial } }

        let output = try Self.run(adb, ["-s", device.serial, "forward", "tcp:0", "localabstract:linux-cast"])
        guard let port = UInt16(output.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw AdbError.commandFailed("could not read the port from \"\(output)\"")
        }
        forward = (adb, device.serial, port)
        return Endpoint(host: "127.0.0.1", port: port)
    }

    func close() {
        guard let forward else { return }
        self.forward = nil
        // Rút cáp thì adb đã tự gỡ rồi, nên lỗi ở đây không quan trọng.
        _ = try? Self.run(forward.adb, ["-s", forward.serial, "forward", "--remove", "tcp:\(forward.port)"])
    }

    private static func run(_ adb: String, _ arguments: [String]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: adb)
        process.arguments = arguments
        let (output, errors) = (Pipe(), Pipe())
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = errors
        do { try process.run() } catch { throw AdbError.commandFailed(error.localizedDescription) }

        // adb có thể treo khi server của nó hỏng; dừng để vòng thử lại chạy tiếp.
        let timeout = DispatchWorkItem { process.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + 10, execute: timeout)
        defer { timeout.cancel() }

        // Kết quả của các lệnh dùng ở đây chỉ vài dòng, không làm đầy pipe còn lại.
        let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        let errorText = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        guard process.terminationStatus == 0, process.terminationReason == .exit else {
            let message = errorText.trimmingCharacters(in: .whitespacesAndNewlines)
            throw AdbError.commandFailed(message.isEmpty ? "command \(arguments.joined(separator: " ")) failed" : message)
        }
        return text
    }
}
