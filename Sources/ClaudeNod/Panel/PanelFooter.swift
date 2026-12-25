import AppKit
import SwiftUI

struct PanelFooter: View {
    @Environment(AppModel.self) private var model
    let showCode: () -> Void

    var body: some View {
        HStack {
            Button("QR Code", systemImage: "qrcode", action: showCode)
                .disabled(model.manager.runningFolders.isEmpty)
            Spacer(minLength: 4)
            Button("Dashboard", systemImage: "chart.bar") { model.windows.show(.dashboard) }
                .keyboardShortcut("d")
            Spacer(minLength: 4)
            Button("Settings", systemImage: "gearshape") { model.windows.show(.settings) }
                .keyboardShortcut(",")
            Spacer(minLength: 4)
            Button("Help", systemImage: "questionmark.circle") { model.windows.show(.help) }
                .labelStyle(.iconOnly)
                .help("Help")
                .keyboardShortcut("?")
            Spacer(minLength: 4)
            Button("Quit", systemImage: "xmark.rectangle", action: quit)
                .labelStyle(.iconOnly)
                .help("Quit Claude Nod")
                .keyboardShortcut("q")
        }
        .buttonStyle(.borderless)
        .lineLimit(1)
        .fixedSize(horizontal: false, vertical: true)
        .padding()
    }

    private func quit() {
        model.closePanel()
        NSApp.terminate(nil)
    }
}
