import CastCore
import Foundation

/// Giữ kết nối tới điện thoại, tự nối lại khi mất.
/// Nhận gói trên luồng mạng, giải mã trên hàng đợi riêng, giao khung cho `renderer` vẽ.
final class CastSession {
    enum Status {
        case connecting
        /// Kích thước màn hình Linux và các tính năng do điện thoại báo.
        case streaming(videoSize: CGSize, capabilities: Capabilities)
        /// Đang chờ để thử lại. `reconnecting` là true nếu trước đó đã từng có hình.
        case retrying(Error, reconnecting: Bool)
    }

    /// Luôn được gọi trên luồng chính.
    var onStatus: ((Status) -> Void)?

    /// Văn bản vừa sao chép bên Linux. Luôn được gọi trên luồng chính.
    var onClipboard: ((String) -> Void)?

    private let tunnel: Tunnel
    private let renderer: VideoRenderer
    private let stats: StatsRecorder

    private let wake = DispatchSemaphore(value: 0)
    private let finished = DispatchSemaphore(value: 0)
    private let lock = NSLock()
    // Các biến dưới đây chỉ dùng khi giữ `lock`.
    private var isStopped = false
    private var connection: Connection?
    private var resolution: StreamResolution
    /// Kết nối hiện tại bị đóng để đổi độ phân giải, không phải do lỗi.
    private var isRestarting = false

    // Hai biến dưới đây chỉ dùng trên luồng mạng.
    private var backoff = ReconnectBackoff()
    private var hasStreamed = false

    private let linkQueue = DispatchQueue(label: "linuxcast.link")

    // Các biến dưới đây chỉ dùng trên `decodeQueue`.
    private let decodeQueue = DispatchQueue(label: "linuxcast.decode", qos: .userInteractive)
    private var gate = FrameGate()
    private var parameterSets: HEVCParameterSets?
    private var decoder: VideoDecoder?

    init(tunnel: Tunnel, renderer: VideoRenderer, stats: StatsRecorder, resolution: StreamResolution) {
        self.resolution = resolution
        self.stats = stats
        self.tunnel = tunnel
        self.renderer = renderer
    }

    func start() {
        report(.connecting)
        let thread = Thread { [self] in
            while !lock.withLock({ isStopped }) {
                do {
                    try connectOnce()
                } catch {
                    let isRestarting = lock.withLock {
                        defer { self.isRestarting = false }
                        return self.isRestarting
                    }
                    report(isRestarting ? .connecting : .retrying(error, reconnecting: hasStreamed))
                }
                _ = wake.wait(timeout: .now() + backoff.nextDelay())
            }
            finished.signal()
        }
        thread.name = "linuxcast.network"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    /// Thử lại ngay, không chờ hết khoảng nghỉ.
    func retryNow() {
        wake.signal()
    }

    /// Giao thức chỉ cho chọn kích thước lúc bắt đầu, nên phải kết nối lại.
    func setResolution(_ resolution: StreamResolution) {
        lock.withLock {
            guard resolution != self.resolution else { return }
            self.resolution = resolution
            guard let connection else { return }
            isRestarting = true
            connection.closeAfterSending() // để RELEASE_ALL tới được điện thoại
            wake.signal()
        }
    }

    /// Bỏ qua nếu không có kết nối.
    func send(_ message: ClientMessage) {
        lock.withLock { connection }?.send(message.encoded())
    }

    /// Kết thúc và dọn `tunnel`. Chờ tối đa 2 giây nên chỉ gọi khi thoát app.
    func stop() {
        lock.withLock {
            isStopped = true
            connection?.closeAfterSending() // để RELEASE_ALL cuối cùng tới được điện thoại
        }
        wake.signal()
        _ = finished.wait(timeout: .now() + 2)
    }

    /// Chạy tới khi mất kết nối; luôn kết thúc bằng lỗi, trừ khi `stop` được gọi.
    private func connectOnce() throws {
        let endpoint = try tunnel.open()
        defer { tunnel.close() }
        let connection = try Connection(host: endpoint.host, port: endpoint.port)
        let (shouldRun, resolution) = lock.withLock {
            self.connection = connection
            return (!isStopped, self.resolution)
        }
        defer { lock.withLock { self.connection = nil } }
        guard shouldRun else { return }
        decodeQueue.async { [self] in gate = FrameGate() }

        // Các biến `watchdog` và `expired` chỉ dùng trên `linkQueue`.
        var watchdog = LinkWatchdog(now: Self.now())
        var expired = false
        let linkTimer = DispatchSource.makeTimerSource(queue: linkQueue)
        linkTimer.setEventHandler {
            if watchdog.isExpired(now: Self.now()) {
                expired = true
                connection.close()
            } else if watchdog.isAcknowledged {
                connection.send(ClientMessage.ping(token: DispatchTime.now().uptimeNanoseconds).encoded())
            }
        }
        linkTimer.schedule(deadline: .now() + 1, repeating: 1)
        linkTimer.resume()
        defer { linkTimer.cancel() }

        connection.send(ClientMessage.hello(
            width: UInt16(resolution.width), height: UInt16(resolution.height), fps: 60, bitrate: 20_000_000,
            capabilities: [.clipboard]
        ).encoded())

        var keyframeTimer: DispatchSourceTimer? // khác nil khi đã nhận HELLO_ACK
        defer { keyframeTimer?.cancel() }

        var parser = PacketParser()
        let buffer = UnsafeMutableRawBufferPointer.allocate(byteCount: 256 * 1024, alignment: 1)
        defer { buffer.deallocate() }
        while true {
            let count = try connection.receive(into: buffer)
            if count == 0 { break }
            parser.append(buffer[..<count])
            while let message = try parser.next() {
                switch message {
                case let .helloAck(ack):
                    guard ack.version == ProtocolLimits.version, ack.codec == HelloAck.codecHEVC else {
                        throw CastSessionError.unsupportedPhone
                    }
                    linkQueue.async { watchdog.acknowledge(now: Self.now()) }
                    if keyframeTimer == nil { keyframeTimer = startKeyframeTimer(connection) }
                    backoff.reset()
                    hasStreamed = true
                    report(.streaming(
                        videoSize: CGSize(width: Int(ack.width), height: Int(ack.height)),
                        capabilities: ack.capabilities
                    ))
                case let .pong(token):
                    let now = DispatchTime.now().uptimeNanoseconds
                    if token <= now {
                        stats.record { $0.pongReceived(roundTrip: Double(now - token) / 1_000_000_000) }
                    }
                    linkQueue.async { watchdog.pong(now: Self.now()) }
                default:
                    if keyframeTimer != nil { handle(message, connection) }
                }
            }
        }
        if linkQueue.sync(execute: { expired }) { throw CastSessionError.noReply }
        throw keyframeTimer == nil ? CastSessionError.serverNotRunning : CastSessionError.closed
    }

    private func handle(_ message: ServerMessage, _ connection: Connection) {
        switch message {
        case let .videoConfig(bytes):
            decodeQueue.async { [self] in configure(bytes) }
        case let .videoFrame(frame):
            let receivedAt = StatsRecorder.now()
            stats.record { $0.frameReceived(bytes: frame.annexB.count) }
            decodeQueue.async { [self] in decode(frame, receivedAt: receivedAt, connection) }
        case let .clipboard(text):
            DispatchQueue.main.async { self.onClipboard?(text) }
        case .helloAck, .cursorShape, .pong:
            break
        }
    }

    private func configure(_ bytes: [UInt8]) {
        guard let sets = HEVCParameterSets(annexB: bytes), sets != parameterSets else { return }
        gate.requireKeyframe()
        parameterSets = sets
        decoder = nil
    }

    private func decode(_ frame: VideoFrame, receivedAt: Double, _ connection: Connection) {
        if gate.shouldDecode(isKeyframe: frame.isKeyframe, sequence: frame.sequence) {
            do {
                let start = StatsRecorder.now()
                let image = try currentDecoder().decode(annexB: frame.annexB)
                stats.record { $0.frameDecoded(duration: StatsRecorder.now() - start) }
                renderer.show(image, receivedAt: receivedAt)
            } catch {
                NSLog("LinuxCast: failed to decode frame \(frame.sequence): \(error)")
                stats.record { $0.frameSkipped() }
                gate.requireKeyframe()
                // Phiên giải mã có thể đã hỏng hẳn (chẳng hạn sau khi máy ngủ), nên tạo lại ở khung khóa tới.
                decoder = nil
            }
        } else {
            stats.record { $0.frameSkipped() }
        }
        requestKeyframeIfNeeded(connection)
    }

    private func currentDecoder() throws -> VideoDecoder {
        if let decoder { return decoder }
        guard let parameterSets else { throw CastSessionError.missingVideoConfig }
        let decoder = try VideoDecoder(parameterSets: parameterSets)
        self.decoder = decoder
        return decoder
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
        if gate.shouldRequestKeyframe(now: Self.now()) {
            connection.send(ClientMessage.requestKeyframe.encoded())
        }
    }

    private static func now() -> Double {
        ProcessInfo.processInfo.systemUptime
    }

    private func report(_ status: Status) {
        DispatchQueue.main.async { self.onStatus?(status) }
    }
}

enum CastSessionError: LocalizedError {
    case unsupportedPhone
    case missingVideoConfig
    case serverNotRunning
    case noReply
    case closed

    var errorDescription: String? {
        switch self {
        case .unsupportedPhone: return "The phone's protocol version or video codec is not supported."
        case .missingVideoConfig: return "No decoder configuration received yet."
        case .serverNotRunning: return "linux-cast is not running on the phone."
        case .noReply: return "The phone is not responding."
        case .closed: return "The phone closed the connection."
        }
    }
}
