import Foundation
import StorageCore

/// For the brain: his choices here are also written down for shakusky's
/// mother (StorageCore/BrainNotes.swift), only on a Mac where she is, after
/// the choice is done. The screenshot and window-check runs write nothing.
extension AppModel {
    static let brain = BrainNotes()

    private static var quietRun: Bool {
        let defaults = UserDefaults.standard
        return defaults.string(forKey: "exportReportTo") != nil || ProcessInfo.processInfo.environment["CLEARANCE_NO_BRAIN"] == "1"
    }

    private func tellBrain(_ rows: [[String: Any]]) {
        guard !Self.quietRun, !rows.isEmpty else { return }
        let brain = Self.brain
        DispatchQueue.global(qos: .utility).async { brain.record(rows) }
    }

    /// Things just moved to the Trash. `copies`: they were picked on the Duplicates tab.
    func noteTrashed(_ moved: [String], bytes: Int64, copies: Bool) {
        guard !moved.isEmpty else { return }
        tellBrain(copies ? BrainLines.copiesCleared(count: moved.count, bytes: bytes)
                         : BrainLines.cleared(paths: moved, bytes: bytes))
    }

    /// The report just saved as a PDF or a CSV.
    func noteExported(_ format: ReportFormat) {
        tellBrain(BrainLines.exported(format.fileExtension))
    }
}
