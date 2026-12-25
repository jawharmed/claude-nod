import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    private var pane: SettingsPane { model.settingsPane ?? .general }

    var body: some View {
        @Bindable var model = model
        NavigationSplitView {
            List(SettingsPane.allCases, selection: $model.settingsPane) { pane in
                Label(pane.title, systemImage: pane.symbol)
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 235)
        } detail: {
            Form {
                switch pane {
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
            .navigationTitle(pane.title)
            .toolbar {
                Button("Help", systemImage: "questionmark.circle") { model.showHelp(pane.helpTopic) }
                    .help("Help")
            }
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
