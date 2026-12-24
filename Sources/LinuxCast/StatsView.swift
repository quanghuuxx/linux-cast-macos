import AppKit
import CastCore

/// Bảng thông số, cập nhật mỗi giây khi đang hiện. Không nhận chuột.
final class StatsView: NSView {
    private let recorder: StatsRecorder
    private let label = NSTextField(labelWithString: "")
    private var timer: Timer?

    var isShown: Bool { !isHidden }

    init(recorder: StatsRecorder) {
        self.recorder = recorder
        super.init(frame: .zero)
        isHidden = true
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.withAlphaComponent(0.7).cgColor
        layer?.cornerRadius = 6
        label.textColor = .white
        label.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        label.maximumNumberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            label.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func toggle() {
        isHidden.toggle()
        timer?.invalidate()
        timer = nil
        guard isShown else { return }
        _ = recorder.snapshot() // bỏ số đo dồn lại từ lúc bảng còn ẩn
        label.stringValue = "Measuring…"
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.label.stringValue = Self.text(for: self.recorder.snapshot())
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    static func text(for stats: StreamStats.Snapshot) -> String {
        func milliseconds(_ value: Double?) -> String {
            value.map { String(format: "%.1f ms", $0 * 1000) } ?? "–"
        }
        func timing(_ value: StreamStats.Timing?) -> String {
            value.map { "\(milliseconds($0.average)), peak \(milliseconds($0.peak))" } ?? "–"
        }
        return [
            ("Frame rate", String(format: "%.0f fps", stats.framesPerSecond)),
            ("Bandwidth", String(format: "%.1f Mbps", stats.megabitsPerSecond)),
            ("Decode", timing(stats.decode)),
            ("Receive → Metal", timing(stats.receiveToSubmit)),
            ("Receive → display", timing(stats.receiveToDisplay)),
            ("PING round trip", milliseconds(stats.roundTrip)),
            ("Dropped frames", "\(stats.replacedFrames) not drawn, \(stats.skippedFrames) not decoded"),
        ]
        .map { $0.0.padding(toLength: 19, withPad: " ", startingAt: 0) + $0.1 }
        .joined(separator: "\n")
    }
}
