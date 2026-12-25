import AppKit

/// The menu bar shown while one of the app's windows is open. It also provides the
/// standard shortcuts, which an app without a menu wouldn't have.
enum MainMenu {
    @MainActor
    static func make(target: AppDelegate) -> NSMenu {
        let menu = NSMenu()
        menu.addItem(submenu(title: "Claude Nod", items: applicationItems(target: target)))
        menu.addItem(submenu(title: String(localized: "Edit"), items: editItems()))
        let window = submenu(title: String(localized: "Window"), items: windowItems(target: target))
        menu.addItem(window)
        NSApp.windowsMenu = window.submenu
        let help = submenu(
            title: String(localized: "Help"),
            items: [item(String(localized: "Claude Nod Help"), #selector(AppDelegate.showHelp), "?", target)])
        menu.addItem(help)
        NSApp.helpMenu = help.submenu
        return menu
    }

    @MainActor
    private static func applicationItems(target: AppDelegate) -> [NSMenuItem] {
        let about = item(String(localized: "About Claude Nod"), #selector(AppDelegate.showAbout), "", target)
        let settings = item(String(localized: "Settings…"), #selector(AppDelegate.showSettings), ",", target)
        let hideOthers = item(
            String(localized: "Hide Others"), #selector(NSApplication.hideOtherApplications(_:)), "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        return [
            about, .separator(), settings, .separator(),
            item(String(localized: "Hide Claude Nod"), #selector(NSApplication.hide(_:)), "h"),
            hideOthers,
            item(String(localized: "Show All"), #selector(NSApplication.unhideAllApplications(_:)), ""),
            .separator(),
            item(String(localized: "Quit Claude Nod"), #selector(NSApplication.terminate(_:)), "q"),
        ]
    }

    @MainActor
    private static func editItems() -> [NSMenuItem] {
        [
            item(String(localized: "Undo"), Selector(("undo:")), "z"),
            item(String(localized: "Redo"), Selector(("redo:")), "Z"),
            .separator(),
            item(String(localized: "Cut"), #selector(NSText.cut(_:)), "x"),
            item(String(localized: "Copy"), #selector(NSText.copy(_:)), "c"),
            item(String(localized: "Paste"), #selector(NSText.paste(_:)), "v"),
            item(String(localized: "Select All"), #selector(NSText.selectAll(_:)), "a"),
        ]
    }

    @MainActor
    private static func windowItems(target: AppDelegate) -> [NSMenuItem] {
        [
            item(String(localized: "Close"), #selector(NSWindow.performClose(_:)), "w"),
            item(String(localized: "Minimize"), #selector(NSWindow.performMiniaturize(_:)), "m"),
            .separator(),
            item(String(localized: "Dashboard"), #selector(AppDelegate.showDashboard), "d", target),
        ]
    }

    @MainActor
    private static func item(
        _ title: String, _ action: Selector, _ key: String, _ target: AnyObject? = nil
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = target
        return item
    }

    @MainActor
    private static func submenu(title: String, items: [NSMenuItem]) -> NSMenuItem {
        let parent = NSMenuItem()
        let menu = NSMenu(title: title)
        items.forEach(menu.addItem)
        parent.submenu = menu
        return parent
    }
}
