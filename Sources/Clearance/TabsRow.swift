import StorageCore
import SwiftUI

/// Map, Duplicates, Growing, Report, then where you are in the folder trail.
/// The picked tab grows and gets an aqua bar under it.
struct TabsRow: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            ForEach(AppModel.Tab.allCases) { tab in
                TabButton(title: tab.rawValue, count: count(for: tab), isOn: model.tab == tab) {
                    model.tab = tab
                }
            }
            Spacer(minLength: Theme.gap)
            statusText
        }
        .padding(.horizontal, 22)
        .frame(height: 52)
    }

    private func count(for tab: AppModel.Tab) -> Int? {
        switch tab {
        case .map, .report: return nil
        case .duplicates: return model.duplicates.isEmpty ? nil : model.duplicates.count
        case .growing: return model.growthFlags.isEmpty ? nil : model.growthFlags.count
        }
    }

    @ViewBuilder private var statusText: some View {
        if let progress = model.scanProgress {
            HStack(spacing: 10) {
                Text("Rescanning, \(SizeFormat.items(progress.itemsSeen)) read")
                    .font(Theme.mono(11))
                    .monospacedDigit()
                WordButton(title: "Stop") { model.cancelScan() }
            }
        } else if model.isRefreshing {
            Text("Checking for changes")
                .font(Theme.mono(11))
                .foregroundStyle(Theme.muted)
        } else if let date = model.lastScan {
            Text("scanned \(date.formatted(.relative(presentation: .named)))")
                .font(Theme.mono(11))
                .foregroundStyle(Theme.quietText)
        }
    }
}

/// A tab as a rounded pill: outlined, or filled phosphor with dark text
/// when picked, so the picked one reads by shape as well as colour.
struct TabButton: View {
    let title: String
    let count: Int?
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title.uppercased())
                    .font(Theme.mono(11, weight: .bold))
                    .tracking(1.8)
                if let count {
                    Text("\(count)")
                        .font(Theme.mono(11, weight: .bold))
                        .monospacedDigit()
                }
            }
            .foregroundStyle(isOn ? Theme.onPhosphor : Theme.phosphor)
            .padding(.horizontal, 18)
            .frame(height: 30)
            .background(Capsule().fill(isOn ? Theme.phosphor : Color.clear))
            .overlay(Capsule().strokeBorder(Theme.phosphor, lineWidth: 1.3))
            .glow(strength: isOn ? 0.8 : 0.45)
            .contentShape(Capsule())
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
            .opacity(configuration.isPressed ? 0.55 : 1)
    }
}
