import AppKit
import StorageCore
import UniformTypeIdentifiers

/// The Growing tab saved as a Markdown file, made to be handed to Claude.
extension AppModel {
    func exportGrowth() {
        guard !history.snapshots.isEmpty else {
            flash("Nothing recorded yet: growth is noted after each check", problem: true)
            return
        }
        let text = GrowthExport.markdown(history: history, flags: growthFlags)
        let panel = NSSavePanel()
        panel.title = "Export Growth"
        panel.prompt = "Export"
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = GrowthExport.fileName(for: Date()) + ".md"
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor in
                do {
                    try Data(text.utf8).write(to: url, options: .atomic)
                    self?.flash("Saved \(url.lastPathComponent)")
                } catch {
                    self?.flash("Couldn't save the growth file there", problem: true)
                }
            }
        }
    }
}
