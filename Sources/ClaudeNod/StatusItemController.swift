import AppKit
import NodCore
import Observation
import SwiftUI

@MainActor
final class StatusItemController: NSObject, NSPopoverDelegate {
    private let model: AppModel
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var popover: NSPopover?
    private var nod: Task<Void, Never>?

    init(model: AppModel) {
        self.model = model
        super.init()
        item.button?.target = self
        item.button?.action = #selector(togglePanel)
        model.closePanel = { [weak self] in self?.popover?.close() }
        model.isPanelOpen = { [weak self] in self?.popover != nil }
        model.showPanel = { [weak self] in self?.showPanel() }
        model.manager.onSessionStarted = { [weak self] in self?.playNod() }
        observeState()
    }

    // MARK: - Icon

    private var style: StatusIcon.Style {
        if model.manager.firstProblem != nil { return .problem }
        return model.manager.runningFolders.isEmpty ? .inactive : .active
    }

    private func observeState() {
        let style = withObservationTracking {
            self.style
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeState() }
        }
        item.button?.image = StatusIcon.image(style)
        item.button?.setAccessibilityLabel(accessibilityLabel(for: style))
    }

    private func accessibilityLabel(for style: StatusIcon.Style) -> String {
        switch style {
        case .active: String(localized: "Claude Nod, Remote Control is on")
        case .inactive: String(localized: "Claude Nod, Remote Control is off")
        case .problem: String(localized: "Claude Nod, needs your attention")
        }
    }

    /// One short nod when a session starts, then still.
    private func playNod() {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion, nod == nil, style == .active else { return }
        nod = Task {
            let frames = 18
            for frame in 1...frames {
                let progress = Double(frame) / Double(frames)
                item.button?.image = StatusIcon.image(.active, lean: sin(progress * .pi))
                try? await Task.sleep(for: .milliseconds(30))
            }
            item.button?.image = StatusIcon.image(style)
            nod = nil
        }
    }

    // MARK: - Panel

    @objc private func togglePanel() {
        if let popover { popover.close() } else { showPanel() }
    }

    func showPanel() {
        guard popover == nil, let button = item.button else { return }
        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        popover.delegate = self
        popover.appearance = NSApp.appearance
        let controller = NSHostingController(rootView: PanelView().environment(model))
        controller.sizingOptions = .preferredContentSize
        popover.contentViewController = controller
        self.popover = popover
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    /// Dropping the popover frees its views until the next click.
    func popoverDidClose(_ notification: Notification) {
        popover?.contentViewController = nil
        popover = nil
    }
}
