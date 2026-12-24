import AppKit

/// Vùng hiện hình Linux, kèm thông báo và nút bấm ở giữa.
final class VideoView: NSView {
    private let renderer: VideoRenderer
    private let label = NSTextField(labelWithString: "")
    private let stack = NSStackView()
    private var actions: [() -> Void] = []

    struct Action {
        let title: String
        let perform: () -> Void
    }

    /// `message` bằng nil thì chỉ hiện hình.
    func show(message: String?, actions: [Action] = []) {
        label.stringValue = message ?? ""
        stack.isHidden = message == nil
        self.actions = actions.map(\.perform)
        // Thông báo được gửi lại sau mỗi lần thử; giữ nguyên nút cũ để không cắt ngang cú bấm.
        let buttons = stack.arrangedSubviews.compactMap { $0 as? NSButton }
        guard buttons.map(\.title) != actions.map(\.title) else { return }
        buttons.forEach { $0.removeFromSuperview() }
        for (index, action) in actions.enumerated() {
            let button = NSButton(title: action.title, target: self, action: #selector(performAction))
            button.tag = index
            stack.addArrangedSubview(button)
        }
    }

    @objc private func performAction(_ sender: NSButton) {
        actions[sender.tag]()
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
        label.alignment = .center
        label.maximumNumberOfLines = 0
        stack.orientation = .vertical
        stack.spacing = 12
        stack.addArrangedSubview(label)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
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
