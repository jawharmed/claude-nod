import NodCore
import SwiftUI

struct ServiceSettings: View {
    @Environment(AppModel.self) private var model

    private var service: MonitoredServiceConfig { model.manager.config.service }

    var body: some View {
        Section {
            Toggle(isOn: model.setting(\.service.isEnabled)) {
                Text("Show a service in the panel")
                Text(
                    "Checks that a service of yours answers, and compares its version with the latest stable release on GitHub."
                )
            }
        }
        if service.isEnabled {
            Section {
                TextField("Name", text: model.setting(\.service.name), prompt: Text("My service"))
                TextField(
                    "Address", text: model.setting(\.service.url),
                    prompt: Text(verbatim: "https://service.example/health"))
                if !service.url.isEmpty, ServiceChecker.serviceURL(service.url) == nil {
                    Caption("Enter a full address that starts with http:// or https://.")
                }
                TextField(
                    "Version field", text: model.setting(\.service.versionField), prompt: Text(verbatim: "version"))
                Caption("Where the version is in the JSON answer. Use dots to go deeper, as in build.version.")
                TextField(
                    "GitHub repository", text: model.setting(\.service.repository), prompt: Text(verbatim: "owner/name")
                )
            }
            Section {
                Picker("Check every", selection: model.setting(\.service.checkEveryHours)) {
                    ForEach([3, 6, 12, 24], id: \.self) { hours in
                        Text(Duration.seconds(hours * 3600), format: .units(allowed: [.hours], width: .wide)).tag(hours)
                    }
                }
            }
        }
    }
}
