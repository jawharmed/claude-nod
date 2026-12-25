import SwiftUI

enum SettingsPane: String, CaseIterable, Identifiable {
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

    var helpTopic: HelpTopic {
        switch self {
        case .general: .gettingStarted
        case .folders: .folders
        case .power: .sleep
        case .command: .openProjects
        case .service: .service
        case .remote: .server
        case .privacy: .security
        }
    }
}
