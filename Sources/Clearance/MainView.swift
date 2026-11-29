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
            Rule()
            switch model.phase {
            case .starting:
                Spacer()
            case .needsAccess:
                AccessView()
            case .scanning:
                ScanningView()
            case .ready:
                TabsRow()
                Rule()
                page
                Rule()
                InfoBar()
            }
        }
        .background(Theme.paper)
        .foregroundStyle(Theme.ink)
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
                HStack(spacing: 0) {
                    TreemapView()
                        .padding(Theme.gap)
                    Rule(vertical: true)
                    FolderList()
                        .frame(width: 320)
                }
            }
        case .duplicates:
            DuplicatesView()
        case .growing:
            GrowthView()
        }
    }
}

/// A hairline in ink.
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
            Text("NOTHING ON THE RACK YET.")
                .font(Theme.display(44))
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
