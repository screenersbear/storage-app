import StorageCore
import SwiftUI

/// Map, Duplicates, Growing, then where you are in the folder trail.
/// The picked tab grows and gets an aqua bar under it.
struct TabsRow: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack(alignment: .center, spacing: 18) {
            ForEach(AppModel.Tab.allCases) { tab in
                TabButton(title: tab.rawValue, count: count(for: tab), isOn: model.tab == tab) {
                    model.tab = tab
                }
            }
            Spacer(minLength: Theme.gap)
            statusText
        }
        .padding(.horizontal, 20)
        .frame(height: 60)
    }

    private func count(for tab: AppModel.Tab) -> Int? {
        switch tab {
        case .map: return nil
        case .duplicates: return model.duplicates.isEmpty ? nil : model.duplicates.count
        case .growing: return model.growthFlags.isEmpty ? nil : model.growthFlags.count
        }
    }

    @ViewBuilder private var statusText: some View {
        if let progress = model.scanProgress {
            HStack(spacing: 10) {
                Text("Rescanning, \(SizeFormat.items(progress.itemsSeen)) read")
                    .font(Theme.caption(12))
                    .monospacedDigit()
                WordButton(title: "Stop") { model.cancelScan() }
            }
        } else if model.isRefreshing {
            Text("Checking for changes")
                .font(Theme.caption(12))
        } else if let date = model.lastScan {
            Text("Scanned \(date.formatted(.relative(presentation: .named)))")
                .font(Theme.caption(12))
                .foregroundStyle(Theme.quietText)
        }
    }
}

/// A tab in the style of a handheld's cross menu: a line icon over a
/// small word. The picked one grows, its icon turns aqua, and a short
/// aqua bar sits under it, so it never relies on colour alone.
struct TabButton: View {
    let title: String
    let count: Int?
    let isOn: Bool
    let action: () -> Void

    private var icon: String {
        switch title {
        case AppModel.Tab.map.rawValue: return "square.split.2x2"
        case AppModel.Tab.duplicates.rawValue: return "square.on.square"
        default: return "chart.line.uptrend.xyaxis"
        }
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: isOn ? 19 : 15, weight: .light))
                    .foregroundStyle(isOn ? Theme.deepAqua : Theme.ink.opacity(0.6))
                    .frame(height: 22)
                HStack(spacing: 5) {
                    Text(title)
                        .font(Theme.caption(12, weight: isOn ? .demiBold : .medium))
                    if let count {
                        Text("\(count)")
                            .font(Theme.caption(10, weight: .demiBold))
                            .monospacedDigit()
                            .padding(.horizontal, 5)
                            .background(Capsule().fill(Theme.aqua.opacity(0.55)))
                    }
                }
                Capsule()
                    .fill(isOn ? Theme.aqua : Color.clear)
                    .frame(width: 22, height: 3)
            }
            .padding(.top, 6)
            .frame(minWidth: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressFlash())
        .animation(.easeOut(duration: 0.15), value: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Dims the label slightly while pressed, so a click always shows.
struct PressFlash: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Theme.ink)
            .opacity(configuration.isPressed ? 0.55 : 1)
    }
}
