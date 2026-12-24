import Foundation

/// Socket TCP chặn: một luồng gọi `receive`, việc gửi chạy trên hàng đợi riêng.
final class Connection {
    private let fd: Int32
    private let sendQueue = DispatchQueue(label: "linuxcast.send", qos: .userInteractive)

    init(host: String, port: UInt16) throws {
        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = SOCK_STREAM
        var addresses: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, String(port), &hints, &addresses) == 0 else { throw POSIXError(.EHOSTUNREACH) }
        defer { freeaddrinfo(addresses) }

        var lastError = POSIXError(.EHOSTUNREACH)
        var candidate = addresses
        while let address = candidate?.pointee {
            let fd = socket(address.ai_family, address.ai_socktype, address.ai_protocol)
            if fd >= 0 {
                if connect(fd, address.ai_addr, address.ai_addrlen) == 0 {
                    var on: Int32 = 1
                    let size = socklen_t(MemoryLayout<Int32>.size)
                    setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &on, size)
                    setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, size)
                    self.fd = fd
                    return
                }
                lastError = Self.currentError()
                Darwin.close(fd)
            }
            candidate = address.ai_next
        }
        throw lastError
    }

    // Chỉ đóng khi không còn ai dùng, để không ghi nhầm vào fd đã được cấp lại.
    deinit { Darwin.close(fd) }

    /// Chờ tới khi có dữ liệu. Trả về 0 khi bên kia đóng kết nối.
    func receive(into buffer: UnsafeMutableRawBufferPointer) throws -> Int {
        while true {
            let count = recv(fd, buffer.baseAddress, buffer.count, 0)
            if count >= 0 { return count }
            if errno != EINTR { throw Self.currentError() }
        }
    }

    /// Lỗi gửi không báo riêng: `receive` cũng sẽ kết thúc.
    func send(_ bytes: [UInt8]) {
        sendQueue.async { [self] in
            bytes.withUnsafeBytes { buffer in
                var sent = 0
                while sent < buffer.count {
                    let count = Darwin.send(fd, buffer.baseAddress! + sent, buffer.count - sent, 0)
                    if count > 0 {
                        sent += count
                    } else if errno != EINTR {
                        close()
                        return
                    }
                }
            }
        }
    }

    /// Đánh thức `receive` đang chờ và kết thúc kết nối.
    func close() {
        shutdown(fd, SHUT_RDWR)
    }

    /// Đóng sau khi mọi gói đã xếp hàng được gửi.
    func closeAfterSending() {
        sendQueue.async { [self] in close() }
    }

    private static func currentError() -> POSIXError {
        POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }
}
