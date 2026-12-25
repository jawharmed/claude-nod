import SwiftUI

struct SettingsView: View {
    private enum Pane: String, CaseIterable, Identifiable {
        case general, folders, power, command, service, remote, privacy

        var id: Self { self }

        var title: LocalizedStringKey {
            switch self {
            case .general: "General"
            case .folders: "Folders"
            case .power: "Sleep and Battery"
            case .command: "nod Command"
            case .service: "Monitored Service"
            case .remote: "Sessions on a Server"
            case .privacy: "Security and Privacy"
            }
        }

        var symbol: String {
            switch self {
            case .general: "gearshape"
            case .folders: "folder"
            case .power: "battery.75percent"
            case .command: "terminal"
            case .service: "waveform.path.ecg"
            case .remote: "server.rack"
            case .privacy: "hand.raised"
            }
        }
    }

    @State private var pane: Pane? = .general

    var body: some View {
        NavigationSplitView {
            List(Pane.allCases, selection: $pane) { pane in
                Label(pane.title, systemImage: pane.symbol)
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 235)
        } detail: {
            Form {
                switch pane ?? .general {
                case .general: GeneralSettings()
                case .folders: FolderSettings()
                case .power: PowerSettings()
                case .command: CommandSettings()
                case .service: ServiceSettings()
                case .remote: RemoteSettings()
                case .privacy: PrivacySettings()
                }
            }
            .formStyle(.grouped)
            .navigationTitle((pane ?? .general).title)
        }
        .frame(minWidth: 640, minHeight: 420)
    }
}

/// Small explanatory text under a setting.
struct Caption: View {
    private let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
