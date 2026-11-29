import StorageCore
import SwiftUI

/// Map, Duplicates, Growing, then where you are in the folder trail.
/// The picked tab gets heavier type and a mango bar under it.
struct TabsRow: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack(spacing: 22) {
            ForEach(AppModel.Tab.allCases) { tab in
                TabButton(title: tab.rawValue, count: count(for: tab), isOn: model.tab == tab) {
                    model.tab = tab
                }
            }
            Spacer(minLength: Theme.gap)
            statusText
        }
        .padding(.horizontal, 20)
        .frame(height: 44)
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

struct TabButton: View {
    let title: String
    let count: Int?
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title.uppercased())
                    .font(Theme.caption(12, weight: isOn ? .demiBold : .medium))
                    .tracking(1.2)
                if let count {
                    Text("\(count)")
                        .font(Theme.caption(11, weight: .demiBold))
                        .monospacedDigit()
                        .padding(.horizontal, 5)
                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 1))
                }
            }
            .padding(.vertical, 12)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(isOn ? Theme.mango : Color.clear)
                    .frame(height: 4)
                    .offset(y: 2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressFlash())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Dims the label slightly while pressed, so a click always shows.
struct PressFlash: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Theme.ink.opacity(configuration.isPressed ? 0.55 : 1))
    }
}
