import NodCore
import SwiftUI

struct FolderSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle("Folders")
            if model.manager.config.folders.isEmpty {
                Text("Add the folder where Claude will work.")
                    .foregroundStyle(.secondary)
            }
            ForEach(model.manager.config.folders) { folder in
                FolderRow(folder: folder, state: model.manager.state(of: folder.id))
            }
            Button("Add Folder…", systemImage: "plus", action: model.addFolder)
                .buttonStyle(.borderless)
                .keyboardShortcut("n")
        }
        .padding()
    }
}

struct SectionTitle: View {
    private let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
    }
}
