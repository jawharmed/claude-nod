import Foundation
import SwiftUI

enum HelpTopic: String, CaseIterable, Identifiable {
    case gettingStarted, panel, folders, memory, openProjects, server, sleep, service, security, troubleshooting

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .gettingStarted: "Getting Started"
        case .panel: "Understand the Panel"
        case .folders: "Folders and Permissions"
        case .memory: "Use Less Memory"
        case .openProjects: "Open a Project from Your Phone"
        case .server: "Sessions on a Server"
        case .sleep: "Sleep and Battery"
        case .service: "Monitored Service"
        case .security: "Account and Notifications"
        case .troubleshooting: "Solve a Problem"
        }
    }

    var symbol: String {
        switch self {
        case .gettingStarted: "flag"
        case .panel: "menubar.rectangle"
        case .folders: "folder"
        case .memory: "memorychip"
        case .openProjects: "iphone"
        case .server: "server.rack"
        case .sleep: "battery.75percent"
        case .service: "waveform.path.ecg"
        case .security: "hand.raised"
        case .troubleshooting: "wrench.and.screwdriver"
        }
    }

    /// Where to change what the topic explains.
    var settingsPane: SettingsPane? {
        switch self {
        case .gettingStarted, .panel, .troubleshooting: nil
        case .folders: .folders
        case .memory: .general
        case .openProjects: .command
        case .server: .remote
        case .sleep: .power
        case .service: .service
        case .security: .privacy
        }
    }

    /// The page of the documentation that says more, in the language of the app.
    var documentation: URL {
        let language = Bundle.main.preferredLocalizations.first == "fr" ? "fr" : "en"
        return Links.documentation.appending(path: "\(language)/\(page).md")
    }

    private var page: String {
        switch self {
        case .gettingStarted, .panel: "getting-started"
        case .folders: "folders-and-permissions"
        case .openProjects: "nod-command"
        case .server: "other-sessions"
        case .sleep: "sleep-and-battery"
        case .service: "monitored-service"
        case .security: "privacy-and-security"
        case .memory, .troubleshooting: "troubleshooting"
        }
    }
}
