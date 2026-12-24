import AppKit

enum FolderPicker {
    @MainActor
    static func choose() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.message = String(localized: "Choose the folder where Claude will work.")
        panel.prompt = String(localized: "Choose")
        NSApp.activate()
        return panel.runModal() == .OK ? panel.url : nil
    }
}
