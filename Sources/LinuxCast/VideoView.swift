import AppKit

/// Vùng hiện hình Linux, kèm dòng thông báo ở giữa.
final class VideoView: NSView {
    private let renderer: VideoRenderer
    private let label = NSTextField(labelWithString: "")

    var message: String? {
        didSet {
            label.stringValue = message ?? ""
            label.isHidden = message == nil
        }
    }

    init(renderer: VideoRenderer) {
        self.renderer = renderer
        super.init(frame: .zero)
        wantsLayer = true
        label.textColor = .white
        label.font = .systemFont(ofSize: 16)
        label.shadow = {
            let shadow = NSShadow()
            shadow.shadowColor = .black
            shadow.shadowBlurRadius = 4
            return shadow
        }()
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) không được dùng") }

    override func makeBackingLayer() -> CALayer { renderer.layer }

    override func layout() {
        super.layout()
        updateSize()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        updateSize()
    }

    private func updateSize() {
        guard let scale = window?.backingScaleFactor else { return }
        renderer.layer.contentsScale = scale
        renderer.resize(to: bounds.size, backingScale: scale)
    }
}
