import AppKit
import NodCore
import ServiceManagement
import SwiftUI

struct GeneralSettings: View {
    @Environment(AppModel.self) private var model
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var detectedPath: String?
    @State private var isSearching = true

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
                Text(model.manager.config.claudePath ?? detectedPath ?? missingPath)
                    .textSelection(.enabled)
            }
            HStack {
                Button("Choose…", action: choosePath)
                if model.manager.config.claudePath != nil {
                    Button("Find Automatically", action: useDetectedPath)
                }
            }
        }
        .task {
            detectedPath = await ClaudeProvider().path(customPath: nil)
            isSearching = false
        }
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

    private var missingPath: String {
        isSearching ? String(localized: "Searching…") : String(localized: "Not found")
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
        } catch  where service.status != .requiresApproval {
            Confirmation.showError(
                String(localized: "Open at login couldn't be changed."), detail: error.localizedDescription)
        } catch {}  // Explained below.
        if opensAtLogin, service.status == .requiresApproval {
            Confirmation.allowInSystemSettings()
            SMAppService.openSystemSettingsLoginItems()
        }
        opensAtLogin = service.status == .enabled
    }

    private func choosePath() {
        let panel = NSOpenPanel()
        panel.showsHiddenFiles = true
        // The usual command is a link to the current version. Its target goes away with the next update.
        panel.resolvesAliases = false
        panel.message = String(localized: "Choose the claude command.")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.manager.updateConfig { $0.claudePath = url.path }
    }

    private func useDetectedPath() {
        model.manager.updateConfig { $0.claudePath = nil }
    }
}
