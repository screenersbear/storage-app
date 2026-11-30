import StorageCore
import SwiftUI

/// What's taking the most space right now: the totals up top, then the
/// biggest things in the scan, with duplicates and fast growth alongside.
/// Export saves the same report as a PDF (for reading or printing) or a CSV.
struct ReportView: View {
    @EnvironmentObject var model: AppModel
    @State private var report: SpaceReport?

    private var reportKey: String {
        "\(model.version)-\(model.duplicates.count)-\(model.growthFlags.count)-\(model.capacity?.free ?? 0)"
    }

    var body: some View {
        Group {
            if let report {
                VStack(spacing: 0) {
                    ReportSummary(report: report)
                    Rule()
                    ScrollView {
                        HStack(alignment: .top, spacing: Theme.gap + 8) {
                            VStack(alignment: .leading, spacing: 22) {
                                ReportList(section: .topLevel, note: "Inside \(report.scanRoot)",
                                           entries: report.topLevel, report: report)
                                ReportList(section: .biggestFolders, note: "At any depth",
                                           entries: report.biggestFolders, report: report)
                            }
                            VStack(alignment: .leading, spacing: 22) {
                                ReportList(section: .biggestFiles, note: "Single files anywhere",
                                           entries: report.biggestFiles, report: report)
                                ReportHighlights(report: report)
                            }
                        }
                        .padding(.horizontal, 22)
                        .padding(.vertical, 18)
                    }
                }
            } else if model.root == nil {
                EmptyScanView()
            } else {
                Color.clear
            }
        }
        .onAppear(perform: rebuild)
        .onChange(of: reportKey) { _ in rebuild() }
    }

    private func rebuild() { report = model.makeReport() }
}

/// The big number, three readouts and the export buttons.
private struct ReportSummary: View {
    @EnvironmentObject var model: AppModel
    let report: SpaceReport

    var body: some View {
        HStack(alignment: .center, spacing: 28) {
            VStack(alignment: .leading, spacing: 4) {
                Theme.label("Space report")
                Text("\(SizeFormat.string(report.scannedTotal)) used")
                    .font(Theme.display(28))
                    .monospacedDigit()
                    .foregroundStyle(Theme.pale)
                HStack(spacing: 0) {
                    Text(report.scanRoot)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(subline)
                        .lineLimit(1)
                        .fixedSize()
                }
                .font(Theme.mono(11))
                .foregroundStyle(Theme.quietText)
            }
            Spacer(minLength: 0)
            readout("Free", report.capacity.map { SizeFormat.string($0.free) } ?? "–",
                    report.capacity.map { "of \(SizeFormat.string($0.total))" } ?? "")
            readout("Extra copies", report.duplicates.isEmpty ? "–" : SizeFormat.string(report.duplicateWaste),
                    report.duplicates.isEmpty ? "not found yet"
                        : report.duplicates.count == 1 ? "1 set" : "\(report.duplicates.count) sets")
            readout("Growing", report.growth.isEmpty ? "0" : "\(report.growth.count)",
                    report.growth.isEmpty ? "nothing fast" : "folders this week")
            HStack(spacing: 0) {
                RingButton(icon: "doc.richtext", title: "Export PDF") { model.exportReport(.pdf) }
                RingButton(icon: "tablecells", title: "Export CSV") { model.exportReport(.csv) }
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
    }

    private var subline: String {
        var text = "  ·  " + SizeFormat.items(report.itemCount)
        if let date = report.scannedAt {
            text += "  ·  scanned \(date.formatted(.relative(presentation: .named)))"
        }
        return text
    }

    private func readout(_ title: String, _ value: String, _ note: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Theme.label(title)
            Text(value)
                .font(Theme.display(18))
                .monospacedDigit()
                .foregroundStyle(Theme.text)
            Text(note)
                .font(Theme.mono(10))
                .foregroundStyle(Theme.muted)
        }
        .frame(minWidth: 96, alignment: .leading)
    }
}

/// A titled list of the biggest things, ranked.
private struct ReportList: View {
    let section: SpaceReport.Section
    let note: String
    let entries: [SpaceReport.Entry]
    let report: SpaceReport

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 10) {
                Pill(text: section.rawValue)
                Text(note)
                    .font(Theme.mono(10))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 6)
                CopyButton(report: report, section: section)
            }
            .padding(.bottom, 8)
            if entries.isEmpty {
                Text("Nothing here.")
                    .font(Theme.caption(12))
                    .foregroundStyle(Theme.muted)
                    .padding(.vertical, 8)
            }
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                ReportRow(rank: index + 1, entry: entry)
                Rule()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ReportRow: View {
    @EnvironmentObject var model: AppModel
    let rank: Int
    let entry: SpaceReport.Entry

    var body: some View {
        HStack(spacing: 10) {
            Text(String(format: "%02d", rank))
                .font(Theme.mono(10, weight: .semibold))
                .foregroundStyle(Theme.dim)
                .frame(width: 20, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: entry.isFolder ? "folder" : "doc")
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.phosphor)
                    Text(entry.name)
                        .font(Theme.caption(13, weight: .demiBold))
                        .lineLimit(1)
                }
                Text(entry.path)
                    .font(Theme.mono(10))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                ShareBar(share: entry.share, isSelected: false)
                    .padding(.top, 2)
            }
            VStack(alignment: .trailing, spacing: 2) {
                Text(SizeFormat.string(entry.bytes))
                    .font(Theme.display(14))
                    .monospacedDigit()
                Text(String(format: "%.1f%%", entry.share * 100))
                    .font(Theme.mono(10))
                    .foregroundStyle(Theme.muted)
            }
            .frame(width: 92, alignment: .trailing)
            HStack(spacing: -10) {
                SmallRing(icon: "square.grid.2x2", help: "Show on the map") { model.focus(path: entry.path) }
                SmallRing(icon: "arrow.up.forward", help: "Reveal in Finder") { model.reveal(entry.path) }
            }
        }
        .padding(.vertical, 6)
    }
}

/// Duplicates and fast growth, a few lines each, with a way to the full tab.
private struct ReportHighlights: View {
    @EnvironmentObject var model: AppModel
    let report: SpaceReport

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header(.duplicates, report.duplicates.isEmpty ? "None found yet"
                   : "\(SizeFormat.string(report.duplicateWaste)) in extra copies", tab: .duplicates)
            ForEach(report.duplicates.prefix(4)) { set in
                line(name: ((set.paths.first ?? "") as NSString).lastPathComponent,
                     detail: "\(set.paths.count) copies, \(SizeFormat.string(set.allocatedEach)) each",
                     value: "+" + SizeFormat.string(set.wasted))
                Rule()
            }
            header(.growth, report.growth.isEmpty ? "Nothing ballooning this week"
                   : "Up a gigabyte or more this week", tab: .growing)
                .padding(.top, 18)
            ForEach(report.growth.prefix(4)) { flag in
                line(name: (flag.path as NSString).lastPathComponent,
                     detail: "Since \(flag.since.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))",
                     value: SizeFormat.growth(flag.growth))
                Rule()
            }
        }
    }

    private func header(_ section: SpaceReport.Section, _ note: String, tab: AppModel.Tab) -> some View {
        HStack(spacing: 10) {
            Pill(text: section.rawValue)
            Text(note)
                .font(Theme.mono(10))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
            Spacer(minLength: 6)
            WordButton(title: "Open \(tab.rawValue)") { model.tab = tab }
            CopyButton(report: report, section: section)
        }
        .padding(.bottom, 4)
    }

    private func line(name: String, detail: String, value: String) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(name).font(Theme.caption(13, weight: .demiBold)).lineLimit(1)
                Text(detail).font(Theme.mono(10)).foregroundStyle(Theme.muted)
            }
            Spacer()
            Text(value)
                .font(Theme.display(14))
                .monospacedDigit()
                .foregroundStyle(Theme.pale)
        }
        .padding(.vertical, 8)
    }
}

/// Copies one section (names, sizes and full paths) to the clipboard, and
/// says "Copied" for a moment so the click shows.
private struct CopyButton: View {
    @EnvironmentObject var model: AppModel
    let report: SpaceReport
    let section: SpaceReport.Section
    @State private var copied = false

    var body: some View {
        Button {
            model.copyReportSection(section, from: report)
            copied = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { copied = false }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: copied ? "checkmark" : "doc.on.clipboard")
                    .font(.system(size: 10, weight: .semibold))
                Text(copied ? "COPIED" : "COPY")
                    .font(Theme.mono(9, weight: .semibold))
                    .tracking(1.4)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .contentShape(Capsule())
        }
        .buttonStyle(CopyStyle(isDone: copied))
        .help("Copy \(section.rawValue.lowercased()) with their locations")
        .accessibilityLabel("Copy \(section.rawValue)")
    }
}

private struct CopyStyle: ButtonStyle {
    let isDone: Bool

    func makeBody(configuration: Configuration) -> some View {
        let lit = configuration.isPressed || isDone
        return configuration.label
            .foregroundStyle(lit ? Theme.onPhosphor : Theme.phosphor)
            .background(Capsule().fill(lit ? Theme.phosphor : Color.clear))
            .overlay(Capsule().strokeBorder(Theme.dim, lineWidth: 1))
            .animation(.easeOut(duration: 0.15), value: lit)
    }
}
