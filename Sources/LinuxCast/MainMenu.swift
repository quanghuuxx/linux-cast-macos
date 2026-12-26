import AppKit
import CastCore

/// Menu của app. Phím tắt ở đây phải khớp với `InputController.isReserved`, nếu không sẽ bị gửi sang Linux.
enum MainMenu {
    static func make(target: AppDelegate) -> NSMenu {
        let app = NSMenu()
        add(to: app, "Send Cmd as Super", #selector(AppDelegate.toggleCommandAsSuper), target: target)
        let speeds = NSMenu()
        for percent in [10, 25, 50, 75, 100, 150, 200] {
            add(to: speeds, "\(percent)%", #selector(AppDelegate.setScrollSpeed), target: target, tag: percent)
        }
        app.addItem(withTitle: "Scroll Speed", action: nil, keyEquivalent: "").submenu = speeds
        app.addItem(.separator())
        add(to: app, "Quit LinuxCast", #selector(NSApplication.terminate), key: "q")

        let view = NSMenu(title: "View")
        add(to: view, "Fit to Window", #selector(AppDelegate.useFitMode), target: target)
        add(to: view, "Actual Size (1:1)", #selector(AppDelegate.useActualPixelsMode), target: target)
        let resolutions = NSMenu()
        for resolution in StreamResolution.allCases {
            add(to: resolutions, "\(resolution.width) × \(resolution.height)", #selector(AppDelegate.setResolution),
                target: target, tag: resolution.rawValue)
        }
        view.addItem(withTitle: "Resolution", action: nil, keyEquivalent: "").submenu = resolutions
        view.addItem(.separator())
        add(to: view, "Statistics", #selector(AppDelegate.toggleStats), target: target,
            key: "i", modifiers: [.command, .shift])
        add(to: view, "Toggle Full Screen", #selector(NSWindow.toggleFullScreen), key: "f", modifiers: [.command, .control])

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
