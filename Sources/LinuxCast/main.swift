import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?
    private var session: CastSession?
    private let adbTunnel = AdbTunnel()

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
            let renderer = try VideoRenderer()
            let view = VideoView(renderer: renderer)
            window.contentView = view
            startSession(renderer: renderer, view: view)
        } catch {
            window.contentView = NSTextField(labelWithString: "Không khởi tạo được Metal: \(error)")
        }
        window.makeKeyAndOrderFront(nil)
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
    }

    private func startSession(renderer: VideoRenderer, view: VideoView) {
        let session: CastSession
        if let endpoint = Endpoint(arguments: CommandLine.arguments) {
            session = CastSession(tunnel: DirectTunnel(endpoint: endpoint), renderer: renderer)
        } else {
            session = CastSession(tunnel: adbTunnel, renderer: renderer)
        }
        session.onStatus = { [weak self] status in
            switch status {
            case .connecting: view.show(message: "Đang kết nối…")
            case .streaming: view.show(message: nil)
            case let .retrying(error, reconnecting):
                let title = reconnecting ? "Đang kết nối lại…\n" : ""
                view.show(message: title + error.localizedDescription, actions: self?.actions(for: error) ?? [])
            }
        }
        session.start()
        self.session = session
    }

    private func actions(for error: Error) -> [VideoView.Action] {
        switch error as? AdbError {
        case .notFound:
            return [VideoView.Action(title: "Chọn file adb…") { [weak self] in self?.chooseAdb() }]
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
        panel.message = "Chọn file adb trong thư mục platform-tools"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        UserDefaults.standard.set(url.path, forKey: AdbTunnel.pathKey)
        session?.retryNow()
    }

    func applicationWillTerminate(_ notification: Notification) {
        session?.stop()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)

let appMenu = NSMenu()
appMenu.addItem(withTitle: "Thoát LinuxCast", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
let appMenuItem = NSMenuItem()
appMenuItem.submenu = appMenu
let mainMenu = NSMenu()
mainMenu.addItem(appMenuItem)
app.mainMenu = mainMenu

app.run()
