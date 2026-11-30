import AppKit
import StorageCore
import SwiftUI

/// The report as a PDF: Letter pages in a print version of the green look,
/// dark green ink on pale paper so it reads (and prints) well.
@MainActor
enum ReportPDF {
    static let pageSize = CGSize(width: 612, height: 792)

    static func data(for report: SpaceReport) -> Data? {
        let pages = SpaceReport.paginate(report.printItems(),
                                         firstPage: ReportPage.firstPageRoom,
                                         otherPages: ReportPage.otherPageRoom)
        let data = NSMutableData()
        var box = CGRect(origin: .zero, size: pageSize)
        let info = [kCGPDFContextTitle as String: "Clearance space report",
                    kCGPDFContextCreator as String: "Clearance"] as CFDictionary
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let pdf = CGContext(consumer: consumer, mediaBox: &box, info) else { return nil }
        for (index, items) in pages.enumerated() {
            let page = ReportPage(report: report, items: items, number: index + 1, count: pages.count)
                .frame(width: pageSize.width, height: pageSize.height)
                .environment(\.colorScheme, .light)
            let renderer = ImageRenderer(content: page)
            renderer.proposedSize = ProposedViewSize(pageSize)
            renderer.render { _, draw in
                pdf.beginPDFPage(nil)
                draw(pdf)
                pdf.endPDFPage()
            }
        }
        pdf.closePDF()
        return data as Data
    }
}

/// Paper colours: the app's greens, turned dark-on-light.
enum Paper {
    private static func hex(_ value: Int) -> Color {
        Color(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
              blue: Double(value & 0xFF) / 255)
    }
    static let sheet = hex(0xF7FBF0)
    static let ink = hex(0x10261A)
    static let accent = hex(0x2E6B34)
    static let muted = hex(0x5B775E)
    static let rule = hex(0xD3E3C6)
    static let track = hex(0xE3EED8)
    static let bar = hex(0x7FB451)
}

/// One printed page: a header (the summary on page one), the lines, a footer.
struct ReportPage: View {
    let report: SpaceReport
    let items: [SpaceReport.PrintItem]
    let number: Int
    let count: Int

    static let margin: CGFloat = 44
    static let top: CGFloat = 40
    static let bottom: CGFloat = 34
    static let footer: CGFloat = 30
    static let summary: CGFloat = 196
    static let header: CGFloat = 46
    private static var contentHeight: Double { Double(ReportPDF.pageSize.height - top - bottom - footer) }
    static let firstPageRoom = contentHeight - Double(summary)
    static let otherPageRoom = contentHeight - Double(header)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if number == 1 {
                PrintSummary(report: report).frame(height: Self.summary, alignment: .top)
            } else {
                runningHeader.frame(height: Self.header, alignment: .top)
            }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    PrintLine(item: item).frame(height: CGFloat(item.height))
                }
            }
            Spacer(minLength: 0)
            footer.frame(height: Self.footer, alignment: .bottom)
        }
        .padding(.horizontal, Self.margin)
        .padding(.top, Self.top)
        .padding(.bottom, Self.bottom)
        .foregroundStyle(Paper.ink)
        .background(Paper.sheet)
    }

    private var runningHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                ClearMark(rings: 3, color: Paper.accent, glows: false).frame(width: 16, height: 16)
                Text("CLEARANCE SPACE REPORT")
                    .font(Theme.mono(8, weight: .semibold)).tracking(2).foregroundStyle(Paper.accent)
                Spacer()
                Text(report.scanRoot)
                    .font(Theme.mono(8)).foregroundStyle(Paper.muted)
                    .lineLimit(1).truncationMode(.middle)
            }
            Rectangle().fill(Paper.rule).frame(height: 1)
        }
    }

    private var footer: some View {
        VStack(spacing: 6) {
            Rectangle().fill(Paper.rule).frame(height: 1)
            HStack {
                Text("Made by Clearance, \(report.madeAt.formatted(date: .long, time: .shortened))")
                Spacer()
                Text("Page \(number) of \(count)")
            }
            .font(Theme.mono(7.5))
            .foregroundStyle(Paper.muted)
        }
    }
}

/// Page one's top: the mark, the total, three readouts and a used-space bar.
private struct PrintSummary: View {
    let report: SpaceReport

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 10) {
                ClearMark(rings: 4, color: Paper.accent, glows: false).frame(width: 26, height: 26)
                Text("CLEARANCE")
                    .font(Theme.display(11, weight: .bold)).tracking(3).foregroundStyle(Paper.accent)
                Spacer()
                Text("SPACE REPORT  ·  \(report.madeAt.formatted(date: .abbreviated, time: .shortened).uppercased())")
                    .font(Theme.mono(7.5, weight: .semibold)).tracking(1.5).foregroundStyle(Paper.muted)
            }
            Text("\(SizeFormat.string(report.scannedTotal)) scanned")
                .font(Theme.display(30))
                .monospacedDigit()
                .padding(.top, 18)
            Text(subline)
                .font(Theme.mono(8))
                .foregroundStyle(Paper.muted)
                .lineLimit(1).truncationMode(.middle)
                .padding(.top, 4)
            HStack(alignment: .top, spacing: 0) {
                readout("Free space", report.capacity.map { SizeFormat.string($0.free) } ?? "Unknown",
                        report.capacity.map { "of \(SizeFormat.string($0.total)) on this disk" } ?? "")
                readout("Extra copies", report.duplicates.isEmpty ? "None found" : SizeFormat.string(report.duplicateWaste),
                        report.duplicates.isEmpty ? "none found yet" : report.duplicates.count == 1 ? "in 1 duplicate set" : "in \(report.duplicates.count) duplicate sets")
                readout("Growing fast", "\(report.growth.count)", report.growth.count == 1 ? "folder this week" : "folders this week")
            }
            .padding(.top, 16)
            if let capacity = report.capacity {
                usedBar(capacity).padding(.top, 12)
            }
            Spacer(minLength: 0)
        }
    }

    private var subline: String {
        var parts = [report.scanRoot, SizeFormat.items(report.itemCount)]
        if let date = report.scannedAt { parts.append("scanned \(date.formatted(date: .abbreviated, time: .shortened))") }
        if report.unreadable > 0 { parts.append("\(report.unreadable) items couldn't be read") }
        return parts.joined(separator: "  ·  ")
    }

    private func readout(_ title: String, _ value: String, _ note: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title.uppercased()).font(Theme.mono(7, weight: .semibold)).tracking(1.6).foregroundStyle(Paper.accent)
            Text(value).font(Theme.display(15)).monospacedDigit()
            Text(note).font(Theme.mono(7.5)).foregroundStyle(Paper.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func usedBar(_ capacity: CapacityStatus) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Paper.track)
                    Capsule().fill(Paper.bar)
                        .frame(width: max(geo.size.width * min(capacity.usedFraction, 1), 3))
                    Capsule().strokeBorder(Paper.accent, lineWidth: 0.6)
                }
            }
            .frame(height: 7)
            Text("\(SizeFormat.string(capacity.used)) used, \(Int((capacity.usedFraction * 100).rounded()))% of the disk")
                .font(Theme.mono(7)).foregroundStyle(Paper.muted)
        }
    }
}

/// One line of the printed report.
private struct PrintLine: View {
    let item: SpaceReport.PrintItem

    var body: some View {
        switch item {
        case .section(let title, let note):
            VStack(alignment: .leading, spacing: 5) {
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(title.uppercased())
                        .font(Theme.mono(8.5, weight: .bold)).tracking(2).foregroundStyle(Paper.accent)
                    Text(note).font(Theme.caption(8)).foregroundStyle(Paper.muted).lineLimit(1)
                }
                Rectangle().fill(Paper.accent).frame(height: 1.2)
            }
            .padding(.bottom, 2)
        case .entry(let rank, let entry):
            row(rank: String(format: "%02d", rank), name: entry.name, path: entry.path,
                value: SizeFormat.string(entry.bytes), share: entry.share)
        case .duplicate(let set):
            duplicate(set)
        case .growth(let flag):
            row(rank: "↑", name: (flag.path as NSString).lastPathComponent,
                path: "\(flag.path)  ·  since \(flag.since.formatted(date: .abbreviated, time: .omitted)), now \(SizeFormat.string(flag.newSize))",
                value: SizeFormat.growth(flag.growth), share: nil)
        case .nothing(let text):
            Text(text).font(Theme.caption(8.5)).italic().foregroundStyle(Paper.muted)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    private func duplicate(_ set: DuplicateSet) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                Text("×\(set.paths.count)").font(Theme.mono(7.5, weight: .semibold)).foregroundStyle(Paper.muted)
                    .frame(width: 18, alignment: .leading)
                VStack(alignment: .leading, spacing: 1.5) {
                    Text("\(((set.paths.first ?? "") as NSString).lastPathComponent)  ·  \(SizeFormat.string(set.allocatedEach)) each")
                        .font(Theme.caption(9.5, weight: .demiBold)).lineLimit(1)
                    ForEach(Array(set.paths.prefix(4).enumerated()), id: \.offset) { index, path in
                        Text(index == 3 && set.paths.count > 4 ? "and \(set.paths.count - 3) more copies" : path)
                            .font(Theme.mono(6.5)).foregroundStyle(Paper.muted)
                            .lineLimit(1).truncationMode(.middle)
                    }
                }
                Spacer(minLength: 8)
                Text("+" + SizeFormat.string(set.wasted)).font(Theme.mono(9, weight: .semibold)).monospacedDigit()
                    .frame(width: 64, alignment: .trailing)
            }
            .padding(.top, 5)
            .frame(maxHeight: .infinity, alignment: .top)
            Rectangle().fill(Paper.rule).frame(height: 0.6)
        }
    }

    private func row(rank: String, name: String, path: String, value: String, share: Double?) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(rank).font(Theme.mono(7.5, weight: .semibold)).foregroundStyle(Paper.muted)
                    .frame(width: 18, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(Theme.caption(9.5, weight: .demiBold)).lineLimit(1)
                    Text(path).font(Theme.mono(6.5)).foregroundStyle(Paper.muted)
                        .lineLimit(1).truncationMode(.middle)
                }
                Spacer(minLength: 8)
                if let share {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Paper.track)
                            Capsule().fill(Paper.bar).frame(width: max(geo.size.width * min(share, 1), 1.5))
                        }
                    }
                    .frame(width: 54, height: 4)
                    Text(String(format: "%.1f%%", share * 100))
                        .font(Theme.mono(7.5)).foregroundStyle(Paper.muted)
                        .frame(width: 34, alignment: .trailing)
                }
                Text(value).font(Theme.mono(9, weight: .semibold)).monospacedDigit()
                    .frame(width: 64, alignment: .trailing)
            }
            .frame(maxHeight: .infinity)
            Rectangle().fill(Paper.rule).frame(height: 0.6)
        }
    }
}
