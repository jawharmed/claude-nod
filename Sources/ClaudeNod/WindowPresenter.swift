import AppKit
import SwiftUI

/// Creates windows on demand and releases them when they close.
@MainActor
final class WindowPresenter: NSObject, NSWindowDelegate {
    enum Kind: String {
        case welcome, settings, dashboard, help, about
    }

    private unowned let model: AppModel
    private var windows: [Kind: NSWindow] = [:]
    private var afterClosing: (() -> Void)?

    init(model: AppModel) {
        self.model = model
    }

    func show(_ kind: Kind) {
        model.closePanel()
        let window = windows[kind] ?? makeWindow(kind)
        windows[kind] = window
        // A Dock icon and a menu bar, but only while a window is open.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    /// Calls `completion` once the Dock icon is gone: that step takes the focus away and would close the panel.
    func close(_ kind: Kind, completion: (() -> Void)? = nil) {
        afterClosing = completion
        windows[kind]?.close()
    }

    private func makeWindow(_ kind: Kind) -> NSWindow {
        let controller = NSHostingController(rootView: content(of: kind))
        let isResizable = [.settings, .dashboard, .help].contains(kind)
        // Resizable windows keep their own size, down to the minimum of their content.
        controller.sizingOptions = isResizable ? .minSize : .preferredContentSize
        let window = NSWindow(contentViewController: controller)
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed  // The help is read next to the settings, not over them.
        window.delegate = self
        window.title = title(of: kind)
        switch kind {
        case .settings, .dashboard, .help:
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            window.setContentSize(kind == .settings ? NSSize(width: 720, height: 520) : NSSize(width: 760, height: 640))
            window.center()
            window.setFrameAutosaveName(kind.rawValue)
        case .welcome, .about:
            window.styleMask = [.titled, .closable, .fullSizeContentView]
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.center()
        }
        return window
    }

    private func title(of kind: Kind) -> String {
        switch kind {
        case .welcome: String(localized: "Welcome to Claude Nod")
        case .settings: String(localized: "Settings")
        case .dashboard: String(localized: "Dashboard")
        case .help: String(localized: "Help")
        case .about: String(localized: "About Claude Nod")
        }
    }

    private func content(of kind: Kind) -> AnyView {
        switch kind {
        case .welcome: AnyView(WelcomeView().environment(model))
        case .settings: AnyView(SettingsView().environment(model))
        case .dashboard: AnyView(DashboardView().environment(model))
        case .help: AnyView(HelpView().environment(model))
        case .about: AnyView(AboutView())
        }
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
            let kind = windows.first(where: { $0.value === window })?.key
        else { return }
        windows[kind] = nil
        // Let AppKit finish closing before the views go away.
        Task {
            window.contentViewController = nil
            if windows.isEmpty { NSApp.setActivationPolicy(.accessory) }
            let completion = afterClosing
            afterClosing = nil
            completion?()
        }
    }
}
