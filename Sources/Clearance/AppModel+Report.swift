import AppKit
import StorageCore
import UniformTypeIdentifiers

/// The space report: built from the current scan and what the app already
/// knows, shown on the Report tab and saved as a PDF or a CSV.
extension AppModel {
    enum ReportFormat {
        case pdf, csv
        var fileExtension: String { self == .pdf ? "pdf" : "csv" }
        var type: UTType { self == .pdf ? .pdf : .commaSeparatedText }
    }

    func makeReport() -> SpaceReport? {
        guard let root else { return nil }
        return SpaceReport.make(root: root, scannedAt: lastScan, capacity: capacity,
                                duplicates: duplicates, growth: isStartupDisk ? growthFlags : [],
                                unreadable: unreadable)
    }

    /// Puts one section of the report on the clipboard as plain text.
    func copyReportSection(_ section: SpaceReport.Section, from report: SpaceReport) {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(report.copyText(for: section), forType: .string)
        flash("Copied \(section.rawValue.lowercased()) to the clipboard")
    }

    /// Asks where to save, with the standard save panel, then writes the file.
    func exportReport(_ format: ReportFormat) {
        guard let report = makeReport() else {
            flash("Scan first, then export the report", problem: true)
            return
        }
        let panel = NSSavePanel()
        panel.title = "Export Report"
        panel.prompt = "Export"
        panel.allowedContentTypes = [format.type]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = SpaceReport.fileName(for: report.madeAt) + "." + format.fileExtension
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor in if self?.write(report, as: format, to: url) == true { self?.noteExported(format) } }
        }
    }

    @discardableResult
    func write(_ report: SpaceReport, as format: ReportFormat, to url: URL) -> Bool {
        do {
            switch format {
            case .pdf:
                guard let data = ReportPDF.data(for: report) else { throw CocoaError(.fileWriteUnknown) }
                try data.write(to: url, options: .atomic)
            case .csv:
                // A byte-order mark so spreadsheets read accented names right.
                try Data(("\u{FEFF}" + report.csv()).utf8).write(to: url, options: .atomic)
            }
            flash("Saved \(url.lastPathComponent)")
            return true
        } catch {
            flash("Couldn't save the report there", problem: true)
            return false
        }
    }

    /// CI only: writes a sample PDF and CSV next to the screenshots.
    func exportReportForScreenshotsOnce() {
        guard !Self.didExportForScreenshots,
              let folder = UserDefaults.standard.string(forKey: "exportReportTo") else { return }
        Self.didExportForScreenshots = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            guard let self, let report = self.makeReport() else { return }
            let base = URL(fileURLWithPath: folder).appendingPathComponent("clearance-report-sample")
            self.write(report, as: .pdf, to: base.appendingPathExtension("pdf"))
            self.write(report, as: .csv, to: base.appendingPathExtension("csv"))
            try? report.copyText(for: .biggestFiles)
                .write(to: URL(fileURLWithPath: folder).appendingPathComponent("clearance-copy-biggest-files.txt"),
                       atomically: true, encoding: .utf8)
        }
    }

    private static var didExportForScreenshots = false
}
