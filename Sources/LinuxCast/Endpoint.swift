/// Địa chỉ lấy từ tham số `--connect HOST:PORT`, dùng để thử với máy chủ giả lập.
struct Endpoint: Equatable {
    let host: String
    let port: UInt16

    init(host: String, port: UInt16) {
        self.host = host
        self.port = port
    }

    init?(arguments: [String]) {
        guard let flag = arguments.firstIndex(of: "--connect"), flag + 1 < arguments.count else { return nil }
        let value = arguments[flag + 1]
        guard let colon = value.lastIndex(of: ":"), colon != value.startIndex,
              let port = UInt16(value[value.index(after: colon)...])
        else { return nil }
        host = String(value[..<colon])
        self.port = port
    }
}
