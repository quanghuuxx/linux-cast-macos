import AppKit

/// Menu của app. Phím tắt ở đây phải khớp với `InputController.isReserved`, nếu không sẽ bị gửi sang Linux.
enum MainMenu {
    static func make(target: AppDelegate) -> NSMenu {
        let app = NSMenu()
        add(to: app, "Gửi Cmd thành Super", #selector(AppDelegate.toggleCommandAsSuper), target: target)
        let speeds = NSMenu()
        for percent in [10, 25, 50, 75, 100, 150, 200] {
            add(to: speeds, "\(percent)%", #selector(AppDelegate.setScrollSpeed), target: target, tag: percent)
        }
        app.addItem(withTitle: "Tốc độ cuộn", action: nil, keyEquivalent: "").submenu = speeds
        app.addItem(.separator())
        add(to: app, "Thoát LinuxCast", #selector(NSApplication.terminate), key: "q")

        let view = NSMenu(title: "Hiển thị")
        add(to: view, "Vừa cửa sổ", #selector(AppDelegate.useFitMode), target: target)
        add(to: view, "Kích thước thật (1:1)", #selector(AppDelegate.useActualPixelsMode), target: target)
        view.addItem(.separator())
        add(to: view, "Bảng thông số", #selector(AppDelegate.toggleStats), target: target,
            key: "i", modifiers: [.command, .shift])
        add(to: view, "Toàn màn hình", #selector(NSWindow.toggleFullScreen), key: "f", modifiers: [.command, .control])

        let menu = NSMenu()
        for submenu in [app, view] {
            let item = NSMenuItem(title: submenu.title, action: nil, keyEquivalent: "")
            item.submenu = submenu
            menu.addItem(item)
        }
        return menu
    }

    private static func add(
        to menu: NSMenu, _ title: String, _ action: Selector, target: AnyObject? = nil,
        key: String = "", modifiers: NSEvent.ModifierFlags = .command, tag: Int = 0
    ) {
        let item = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        item.target = target
        item.tag = tag
    }
}
