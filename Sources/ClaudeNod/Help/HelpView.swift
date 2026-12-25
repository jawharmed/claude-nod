import SwiftUI

struct HelpView: View {
    @Environment(AppModel.self) private var model

    private var topic: HelpTopic { model.helpTopic ?? .gettingStarted }

    var body: some View {
        @Bindable var model = model
        NavigationSplitView {
            List(HelpTopic.allCases, selection: $model.helpTopic) { topic in
                Label(topic.title, systemImage: topic.symbol)
            }
            .navigationSplitViewColumnWidth(min: 220, ideal: 270)
        } detail: {
            Form {
                HelpContent(topic: topic)
                Section {
                    HStack {
                        if let pane = topic.settingsPane {
                            Button("Open These Settings") { model.showSettings(pane) }
                        }
                        Spacer()
                        Link("Read More on GitHub", destination: topic.documentation)
                    }
                }
            }
            .formStyle(.grouped)
            .id(topic)  // Each topic opens at its top.
        }
        .frame(minWidth: 680, minHeight: 420)
    }
}
