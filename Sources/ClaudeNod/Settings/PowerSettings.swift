import NodCore
import SwiftUI

struct PowerSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            Toggle(isOn: model.setting(\.preventsSleep)) {
                Text("Keep this Mac awake while a folder is running")
                Text(
                    "The display can still turn off. Closing the lid still puts the Mac to sleep, and sessions wait until it wakes."
                )
            }
        }
        Section {
            Picker("On battery", selection: model.setting(\.batteryPolicy)) {
                Text("Change nothing").tag(BatteryPolicy.unchanged)
                Text("Let the Mac sleep").tag(BatteryPolicy.allowSleep)
                Text("Stop the servers").tag(BatteryPolicy.stopServers)
            }
            if model.manager.config.batteryPolicy == .stopServers {
                Caption(
                    "Folders start again when you plug in. Sessions come back if that takes less than about 4 hours.")
            }
        }
    }
}
