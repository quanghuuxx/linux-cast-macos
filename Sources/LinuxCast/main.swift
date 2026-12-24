import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?
    private var session: CastSession?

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
        // Tự tìm điện thoại qua adb sẽ làm ở bước 3.
        guard let endpoint = Endpoint(arguments: CommandLine.arguments) else {
            view.message = "Chạy app với --connect HOST:PORT"
            return
        }
        let session = CastSession(host: endpoint.host, port: endpoint.port, renderer: renderer)
        session.onStatus = { status in
            switch status {
            case .connecting: view.message = "Đang kết nối…"
            case .streaming: view.message = nil
            case let .disconnected(reason): view.message = reason
            }
        }
        session.start()
        self.session = session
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
