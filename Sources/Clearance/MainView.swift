import StorageCore
import SwiftUI

/// The one window: header, tabs, the page for the tab, and the info bar.
/// Controls sit in their own rows and never cover the map or lists.
struct MainView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(spacing: 0) {
            HeaderBar()
            switch model.phase {
            case .starting:
                Spacer()
            case .needsAccess:
                AccessView()
            case .scanning:
                ScanningView()
            case .ready:
                TabsRow()
                page
                InfoBar()
                    .background(PanelBackground())
                    .padding([.horizontal, .bottom], Theme.gap)
            }
        }
        .background(alignment: .top) {
            GeometryReader { geo in
                ZStack(alignment: .topLeading) {
                    Theme.ground
                    LiveWave(color: Theme.faint)
                        .frame(width: geo.size.width * 0.66, height: 150)
                        .offset(x: geo.size.width * 0.36, y: 4)
                }
            }
        }
        .foregroundStyle(Theme.text)
        .tint(Theme.phosphor)
        .preferredColorScheme(.dark)
        .onAppear { OpenWindowBridge.open = { openWindow(id: "main") } }
        .alert(
            model.pendingTrash.map { model.trashQuestion($0) } ?? "",
            isPresented: Binding(get: { model.pendingTrash != nil },
                                 set: { if !$0 && model.pendingTrash != nil { model.cancelTrash() } }),
            presenting: model.pendingTrash
        ) { _ in
            Button("Move to Trash", role: .destructive) { model.confirmTrash() }
            Button("Cancel", role: .cancel) { model.cancelTrash() }
        } message: { plan in
            Text(model.trashDetail(plan))
        }
    }

    @ViewBuilder private var page: some View {
        switch model.tab {
        case .map:
            if model.root == nil {
                EmptyScanView()
            } else {
                HStack(spacing: Theme.gap) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Theme.label("Size map")
                            Spacer()
                            Theme.label("Bigger = more contours")
                        }
                        TreemapView()
                    }
                    .padding(14)
                    .background(PanelBackground())
                    FolderList()
                        .frame(width: 330)
                        .background(PanelBackground())
                        .clipShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                }
                .overlayPreferenceValue(ConnectorAnchors.self) { anchors in
                    GeometryReader { geo in
                        if let tile = anchors["tile"], let row = anchors["row"], let list = anchors["list"] {
                            let tileRect = geo[tile]
                            let rowRect = geo[row]
                            let listRect = geo[list]
                            if rowRect.midY > listRect.minY + 6 && rowRect.midY < listRect.maxY - 6 {
                                // Leave the tile's right edge level with the row where it can,
                                // so the curve runs across tile bodies, not their labels.
                                let target = rowRect.midY - 4
                                let startY = tileRect.height > 80
                                    ? min(max(target, tileRect.minY + 56), tileRect.maxY - 14)
                                    : tileRect.midY
                                Connector(from: CGPoint(x: tileRect.maxX - 2, y: startY),
                                          to: CGPoint(x: rowRect.minX + 9, y: target),
                                          key: model.selected?.path ?? "")
                            }
                        }
                    }
                }
                .padding(.horizontal, Theme.gap)
                .padding(.bottom, Theme.gap)
            }
        case .duplicates:
            DuplicatesView()
                .background(PanelBackground())
                .clipShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                .padding([.horizontal, .bottom], Theme.gap)
        case .report:
            ReportView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(PanelBackground())
                .clipShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                .padding([.horizontal, .bottom], Theme.gap)
        case .growing:
            GrowthView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(PanelBackground())
                .clipShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                .padding([.horizontal, .bottom], Theme.gap)
        }
    }
}

/// A faint green hairline.
struct Rule: View {
    var vertical = false
    var body: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(width: vertical ? 1 : nil, height: vertical ? nil : 1)
    }
}

/// Nothing scanned for this place yet.
struct EmptyScanView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Spacer()
            Text("Nothing on the rack yet.")
                .font(Theme.display(40))
            Text("Scan to see what's taking up the room.")
                .font(Theme.caption(14))
                .foregroundStyle(Theme.quietText)
            WordButton(title: "Scan now") { model.startScan() }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(48)
    }
}
