import NodCore
import SwiftUI

struct RemoteSettings: View {
    @Environment(AppModel.self) private var model

    private var config: RemoteHostConfig { model.manager.config.remote }

    var body: some View {
        Section {
            Toggle(isOn: model.setting(\.remote.isEnabled)) {
                Text("Show the sessions of a server")
                Text("When you open the panel, connects with your SSH access and asks Claude Code for its sessions.")
            }
        }
        if config.isEnabled {
            Section {
                TextField("Server", text: model.setting(\.remote.host), prompt: Text(verbatim: "my-server"))
                if !config.host.isEmpty, !config.hasValidHost {
                    Caption("Enter a name without spaces, such as my-server or you@server.example.")
                }
                Caption(
                    "A name from your SSH configuration, or user@address. Claude Nod can't type a password or a passphrase: your key must be loaded in the SSH agent."
                )
            }
            Section {
                HStack {
                    RemoteStatusText(remote: model.remote)
                    Spacer()
                    Button("Check Now") { Task { await model.remote.refresh() } }
                        .disabled(!config.hasValidHost || model.remote.isChecking)
                }
            }
        }
    }
}
