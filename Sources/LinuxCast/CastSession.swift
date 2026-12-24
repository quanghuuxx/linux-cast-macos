import CastCore
import Foundation

/// Một phiên xem: nhận gói trên luồng mạng, giải mã trên hàng đợi riêng, giao khung cho `renderer` vẽ.
final class CastSession {
    enum Status {
        case connecting
        case streaming
        case disconnected(String)
    }

    /// Luôn được gọi trên luồng chính.
    var onStatus: ((Status) -> Void)?

    private let host: String
    private let port: UInt16
    private let renderer: VideoRenderer

    // Các biến dưới đây chỉ dùng trên `decodeQueue`.
    private let decodeQueue = DispatchQueue(label: "linuxcast.decode", qos: .userInteractive)
    private var gate = FrameGate()
    private var parameterSets: HEVCParameterSets?
    private var decoder: VideoDecoder?

    init(host: String, port: UInt16, renderer: VideoRenderer) {
        self.host = host
        self.port = port
        self.renderer = renderer
    }

    func start() {
        report(.connecting)
        let thread = Thread { [self] in
            do {
                try run()
                report(.disconnected("Điện thoại đã đóng kết nối"))
            } catch {
                report(.disconnected("Mất kết nối: \(error.localizedDescription)"))
            }
        }
        thread.name = "linuxcast.network"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    private func run() throws {
        let connection = try Connection(host: host, port: port)
        defer { connection.close() }
        connection.send(ClientMessage.hello(
            width: 1920, height: 1080, fps: 60, bitrate: 20_000_000, capabilities: []
        ).encoded())

        var keyframeTimer: DispatchSourceTimer? // khác nil khi đã nhận HELLO_ACK
        defer { keyframeTimer?.cancel() }

        var parser = PacketParser()
        let buffer = UnsafeMutableRawBufferPointer.allocate(byteCount: 256 * 1024, alignment: 1)
        defer { buffer.deallocate() }
        while true {
            let count = try connection.receive(into: buffer)
            if count == 0 { return }
            parser.append(buffer[..<count])
            while let message = try parser.next() {
                if case let .helloAck(ack) = message {
                    guard ack.version == ProtocolLimits.version, ack.codec == HelloAck.codecHEVC else {
                        throw CastSessionError.unsupportedPhone
                    }
                    if keyframeTimer == nil { keyframeTimer = startKeyframeTimer(connection) }
                    report(.streaming)
                } else if keyframeTimer != nil {
                    handle(message, connection)
                }
            }
        }
    }

    private func handle(_ message: ServerMessage, _ connection: Connection) {
        switch message {
        case let .videoConfig(bytes):
            decodeQueue.async { [self] in configure(bytes) }
        case let .videoFrame(frame):
            decodeQueue.async { [self] in decode(frame, connection) }
        case .helloAck, .cursorShape, .clipboard, .pong:
            break
        }
    }

    private func configure(_ bytes: [UInt8]) {
        guard let sets = HEVCParameterSets(annexB: bytes), sets != parameterSets else { return }
        gate.requireKeyframe()
        do {
            decoder = try VideoDecoder(parameterSets: sets)
            parameterSets = sets
        } catch {
            decoder = nil
            parameterSets = nil
            NSLog("LinuxCast: không tạo được bộ giải mã: \(error)")
        }
    }

    private func decode(_ frame: VideoFrame, _ connection: Connection) {
        if gate.shouldDecode(isKeyframe: frame.isKeyframe, sequence: frame.sequence) {
            do {
                guard let decoder else { throw CastSessionError.missingVideoConfig }
                renderer.show(try decoder.decode(annexB: frame.annexB))
            } catch {
                NSLog("LinuxCast: lỗi giải mã khung \(frame.sequence): \(error)")
                gate.requireKeyframe()
            }
        }
        requestKeyframeIfNeeded(connection)
    }

    /// Để vẫn xin lại được khung khóa khi màn hình đứng yên, không có khung nào tới.
    private func startKeyframeTimer(_ connection: Connection) -> DispatchSourceTimer {
        let timer = DispatchSource.makeTimerSource(queue: decodeQueue)
        timer.setEventHandler { [self] in requestKeyframeIfNeeded(connection) }
        timer.schedule(deadline: .now() + 0.5, repeating: 0.5)
        timer.resume()
        return timer
    }

    private func requestKeyframeIfNeeded(_ connection: Connection) {
        if gate.shouldRequestKeyframe(now: ProcessInfo.processInfo.systemUptime) {
            connection.send(ClientMessage.requestKeyframe.encoded())
        }
    }

    private func report(_ status: Status) {
        DispatchQueue.main.async { self.onStatus?(status) }
    }
}

enum CastSessionError: LocalizedError {
    case unsupportedPhone
    case missingVideoConfig

    var errorDescription: String? {
        switch self {
        case .unsupportedPhone: return "Phiên bản hoặc kiểu nén của điện thoại không được hỗ trợ"
        case .missingVideoConfig: return "Chưa có thông tin giải mã"
        }
    }
}
