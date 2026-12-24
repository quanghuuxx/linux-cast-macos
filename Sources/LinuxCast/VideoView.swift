import AppKit
import CastCore

/// Vùng hiện hình Linux và nhận chuột, kèm thông báo và nút bấm ở giữa.
final class VideoView: NSView {
    private let renderer: VideoRenderer
    private let input: InputController
    private let label = NSTextField(labelWithString: "")
    private let stack = NSStackView()
    private var actions: [() -> Void] = []

    /// Khác nil khi đang có hình; dùng để đổi tọa độ chuột.
    var videoSize: CGSize? {
        didSet { updateLayout() }
    }

    var mode = Viewport.Mode.fit {
        didSet { updateLayout() }
    }

    private var viewport: Viewport?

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

    /// Đặt `overlay` ở góc trên bên trái.
    func addOverlay(_ overlay: NSView) {
        overlay.translatesAutoresizingMaskIntoConstraints = false
        addSubview(overlay)
        NSLayoutConstraint.activate([
            overlay.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            overlay.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 12),
        ])
    }

    @objc private func performAction(_ sender: NSButton) {
        actions[sender.tag]()
    }

    init(renderer: VideoRenderer, input: InputController) {
        self.renderer = renderer
        self.input = input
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
        updateLayout()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        updateLayout()
    }

    private func updateLayout() {
        guard let window else { return }
        let scale = window.backingScaleFactor
        renderer.layer.contentsScale = scale
        renderer.setLayout(viewSize: bounds.size, backingScale: scale, mode: mode)
        viewport = videoSize.flatMap {
            Viewport(viewSize: bounds.size, videoSize: $0, backingScale: scale, mode: mode)
        }
        window.invalidateCursorRects(for: self)
    }

    // MARK: - Chuột

    /// Con trỏ đã nằm sẵn trong video nên ẩn con trỏ của macOS trên vùng hình.
    private static let hiddenCursor = NSCursor(
        image: NSImage(size: NSSize(width: 16, height: 16), flipped: false) { _ in true }, hotSpot: .zero)

    override func resetCursorRects() {
        guard let viewport else { return }
        addCursorRect(viewport.contentRect.intersection(bounds), cursor: Self.hiddenCursor)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect], owner: self))
    }

    override func mouseMoved(with event: NSEvent) { move(event) }
    override func mouseDragged(with event: NSEvent) { move(event) }
    override func rightMouseDragged(with event: NSEvent) { move(event) }
    override func otherMouseDragged(with event: NSEvent) { move(event) }

    override func mouseDown(with event: NSEvent) { press(.left, event) }
    override func mouseUp(with event: NSEvent) { release(.left, event) }
    override func rightMouseDown(with event: NSEvent) { press(.right, event) }
    override func rightMouseUp(with event: NSEvent) { release(.right, event) }
    override func otherMouseDown(with event: NSEvent) {
        if event.buttonNumber == 2 { press(.middle, event) }
    }
    override func otherMouseUp(with event: NSEvent) {
        if event.buttonNumber == 2 { release(.middle, event) }
    }

    override func scrollWheel(with event: NSEvent) {
        if viewport?.contentRect.contains(location(of: event)) == true { input.scroll(event) }
    }

    private func location(of event: NSEvent) -> CGPoint {
        convert(event.locationInWindow, from: nil)
    }

    private func move(_ event: NSEvent) {
        if let viewport { input.move(to: viewport.remotePoint(from: location(of: event))) }
    }

    private func press(_ button: MouseButton, _ event: NSEvent) {
        let point = location(of: event)
        guard let viewport, viewport.contentRect.contains(point) else { return }
        input.press(button, at: viewport.remotePoint(from: point))
    }

    private func release(_ button: MouseButton, _ event: NSEvent) {
        if let viewport { input.release(button, at: viewport.remotePoint(from: location(of: event))) }
    }
}
