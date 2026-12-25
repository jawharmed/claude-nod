import NodCore
import SwiftUI

struct CodeView: View {
    @Environment(AppModel.self) private var model
    @State private var selection: FolderConfig.ID?
    let goBack: () -> Void

    private var folders: [FolderConfig] { model.manager.runningFolders }
    private var selected: FolderConfig? { folders.first { $0.id == selection } ?? folders.first }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Button("Back", systemImage: "chevron.left", action: goBack)
                    .buttonStyle(.borderless)
                    .keyboardShortcut(.cancelAction)
                Spacer()
            }
            if folders.count > 1 {
                Picker("Folder", selection: selectedID) {
                    ForEach(folders) { Text($0.name).tag(Optional($0.id)) }
                }
            }
            if let folder = selected, let link = model.manager.state(of: folder.id).link {
                CodeImage(link: link)
                Text("Scan with your phone to open \(folder.name) in Claude.")
                    .multilineTextAlignment(.center)
                Link("Open on this Mac", destination: link)
            } else {
                ContentUnavailableView(
                    "No link yet", systemImage: "qrcode",
                    description: Text("The link appears once the folder is connected."))
            }
        }
        .padding()
    }

    private var selectedID: Binding<FolderConfig.ID?> {
        Binding(get: { selected?.id }, set: { selection = $0 })
    }
}

private struct CodeImage: View {
    let link: URL

    var body: some View {
        if let image = QRCode.image(for: link) {
            Image(decorative: image, scale: 1)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
                .frame(width: 180)
                .padding(12)
                // Scanners need dark on light, whatever the appearance.
                .background(.white, in: .rect(cornerRadius: 12))
                .accessibilityElement()
                .accessibilityLabel("QR code")
        }
    }
}
