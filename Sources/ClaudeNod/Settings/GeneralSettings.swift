import AppKit
import NodCore
import ServiceManagement
import SwiftUI

struct GeneralSettings: View {
    @Environment(AppModel.self) private var model
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var detectedPath: String?

    var body: some View {
        Section {
            Toggle(isOn: $opensAtLogin) {
                Text("Open at login")
                Text("Folders that were on start again when you log in.")
            }
            .onChange(of: opensAtLogin) { updateLoginItem() }
        }
        Section("Claude Code") {
            LabeledContent("Location") {
                Text(model.manager.config.claudePath ?? detectedPath ?? String(localized: "Not found"))
                    .textSelection(.enabled)
            }
            HStack {
                Button("Choose…", action: choosePath)
                if model.manager.config.claudePath != nil {
                    Button("Find Automatically", action: useDetectedPath)
                }
            }
        }
        .task { detectedPath = await ClaudeProvider().path(customPath: nil) }
        Section("Sessions") {
            Toggle(isOn: model.setting(\.startsSessionsOnDemand)) {
                Text("Start sessions on demand")
                Text(
                    "When a folder starts, its session closes until you send a message. This saves a lot of memory, but the first answer takes a few more seconds."
                )
            }
            Toggle(isOn: asksBeforeStopping) {
                Text("Ask before stopping idle sessions")
                Text("Claude Nod always asks while Claude is working.")
            }
        }
    }

    private var asksBeforeStopping: Binding<Bool> {
        let skips = model.setting(\.skipsIdleStopConfirmation)
        return Binding(get: { !skips.wrappedValue }, set: { skips.wrappedValue = !$0 })
    }

    private func updateLoginItem() {
        let service = SMAppService.mainApp
        guard opensAtLogin != (service.status == .enabled) else { return }
        do {
            if opensAtLogin { try service.register() } else { try service.unregister() }
        } catch {
            Confirmation.showError(
                String(localized: "Open at login couldn't be changed."), detail: error.localizedDescription)
        }
        opensAtLogin = service.status == .enabled
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }

    private func choosePath() {
        let panel = NSOpenPanel()
        panel.showsHiddenFiles = true
        panel.message = String(localized: "Choose the claude command.")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.manager.updateConfig { $0.claudePath = url.path }
    }

    private func useDetectedPath() {
        model.manager.updateConfig { $0.claudePath = nil }
    }
}
