import AppKit
import CastCore

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private static let commandAsSuperKey = "commandAsSuper"
    private static let scrollSpeedKey = "scrollSpeedPercent"
    private static let resolutionKey = "resolutionHeight"

    private var window: NSWindow?
    private var session: CastSession?
    private var view: VideoView?
    private let stats = StatsRecorder()
    private lazy var statsView = StatsView(recorder: stats)
    private let adbTunnel = AdbTunnel()
    private lazy var input = InputController(
        commandMapping: UserDefaults.standard.bool(forKey: Self.commandAsSuperKey) ? .super : .control
    ) { [weak self] message in
        self?.session?.send(message)
    }
    private lazy var clipboard = ClipboardController { [weak self] message in
        self?.session?.send(message)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 960, height: 540),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "LinuxCast"
        window.backgroundColor = .black
        window.isReleasedWhenClosed = false
        window.center()
        do {
            let renderer = try VideoRenderer(stats: stats)
            let view = VideoView(renderer: renderer, input: input)
            view.addOverlay(statsView)
            self.view = view
            window.contentView = view
            applyScrollSpeed()
            observeInput(in: window)
            startSession(renderer: renderer, view: view)
        } catch {
            window.contentView = NSTextField(labelWithString: "Could not start Metal: \(error)")
        }
        window.makeKeyAndOrderFront(nil)
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
    }

    private func startSession(renderer: VideoRenderer, view: VideoView) {
        let session: CastSession
        if let endpoint = Endpoint(arguments: CommandLine.arguments) {
            session = CastSession(
                tunnel: DirectTunnel(endpoint: endpoint), renderer: renderer, stats: stats, resolution: resolution)
        } else {
            session = CastSession(tunnel: adbTunnel, renderer: renderer, stats: stats, resolution: resolution)
        }
        session.onStatus = { [weak self] status in
            switch status {
            case .connecting:
                view.show(message: "Connecting…")
            case let .streaming(videoSize, capabilities):
                view.show(message: nil)
                view.videoSize = videoSize
                self?.input.isEnabled = true
                self?.clipboard.isEnabled = capabilities.contains(.clipboard)
                if view.window?.isKeyWindow == true { self?.clipboard.sendIfChanged() }
            case let .retrying(error, reconnecting):
                self?.input.isEnabled = false
                self?.clipboard.isEnabled = false
                view.videoSize = nil
                let title = reconnecting ? "Reconnecting…\n" : ""
                view.show(message: title + error.localizedDescription, actions: self?.actions(for: error) ?? [])
            }
        }
        session.onClipboard = { [weak self] text in self?.clipboard.receive(text) }
        session.start()
        self.session = session
    }

    private func observeInput(in window: NSWindow) {
        // Bắt trước khi AppKit xử lý: macOS không chuyển keyUp cho cửa sổ khi đang giữ Cmd.
        NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self, weak window] event in
            guard let self, let window, window.isKeyWindow else { return event }
            return self.input.handleKey(event) ? nil : event
        }

        let release: (Notification) -> Void = { [weak self] _ in self?.input.releaseAll() }
        let center = NotificationCenter.default
        center.addObserver(forName: NSWindow.didResignKeyNotification, object: window, queue: nil, using: release)
        center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: window, queue: nil) { [weak self] _ in
            self?.clipboard.sendIfChanged()
        }
        center.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: nil, using: release)
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willSleepNotification, object: nil, queue: .main, using: release)
    }

    private func actions(for error: Error) -> [VideoView.Action] {
        switch error as? AdbError {
        case .notFound:
            return [VideoView.Action(title: "Choose adb File…") { [weak self] in self?.chooseAdb() }]
        case let .needsChoice(devices):
            return devices.map { device in
                VideoView.Action(title: device.displayName) { [weak self] in
                    self?.adbTunnel.choose(serial: device.serial)
                    self?.session?.retryNow()
                }
            }
        default:
            return []
        }
    }

    private func chooseAdb() {
        let panel = NSOpenPanel()
        panel.message = "Choose the adb file in the platform-tools folder"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        UserDefaults.standard.set(url.path, forKey: AdbTunnel.pathKey)
        session?.retryNow()
    }

    @objc func toggleCommandAsSuper() {
        input.commandMapping = input.commandMapping == .super ? .control : .super
        UserDefaults.standard.set(input.commandMapping == .super, forKey: Self.commandAsSuperKey)
    }

    /// Phần trăm; `tag` của mục menu dùng cùng đơn vị.
    private var scrollSpeedPercent: Int {
        let saved = UserDefaults.standard.integer(forKey: Self.scrollSpeedKey)
        return saved > 0 ? saved : 100
    }

    @objc func setScrollSpeed(_ item: NSMenuItem) {
        UserDefaults.standard.set(item.tag, forKey: Self.scrollSpeedKey)
        applyScrollSpeed()
    }

    private func applyScrollSpeed() {
        input.scrollSpeed = Double(scrollSpeedPercent) / 100
    }

    private var resolution: StreamResolution {
        StreamResolution(rawValue: UserDefaults.standard.integer(forKey: Self.resolutionKey)) ?? .fullHD
    }

    @objc func setResolution(_ item: NSMenuItem) {
        UserDefaults.standard.set(item.tag, forKey: Self.resolutionKey)
        session?.setResolution(resolution)
    }

    @objc func toggleStats() { statsView.toggle() }

    @objc func useFitMode() { view?.mode = .fit }
    @objc func useActualPixelsMode() { view?.mode = .actualPixels }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(toggleCommandAsSuper): item.state = input.commandMapping == .super ? .on : .off
        case #selector(setScrollSpeed): item.state = item.tag == scrollSpeedPercent ? .on : .off
        case #selector(setResolution): item.state = item.tag == resolution.rawValue ? .on : .off
        case #selector(toggleStats): item.state = statsView.isShown ? .on : .off
        case #selector(useFitMode): item.state = view?.mode == .fit ? .on : .off
        case #selector(useActualPixelsMode): item.state = view?.mode == .actualPixels ? .on : .off
        default: break
        }
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        input.releaseAll()
        session?.stop()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
