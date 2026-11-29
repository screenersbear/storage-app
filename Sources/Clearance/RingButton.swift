import SwiftUI

/// The house button: a thin ring with a line icon and a small word under it.
/// It fills with aqua while pressed, so every click shows. A disabled ring
/// keeps its place, so rows of buttons never shift.
struct RingButton: View {
    let icon: String
    let title: String
    var isEnabled = true
    var isOn = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .light))
                    .frame(width: Theme.ringSize, height: Theme.ringSize)
                Text(title)
                    .font(Theme.caption(10, weight: .medium))
                    .lineLimit(1)
            }
            .frame(width: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(RingStyle(isOn: isOn))
        .disabled(!isEnabled)
        .help(title)
        .accessibilityLabel(title)
    }
}

struct RingStyle: ButtonStyle {
    var isOn = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Theme.ink.opacity(isEnabled ? 1 : 0.3))
            .background(alignment: .top) {
                Circle()
                    .fill(configuration.isPressed || isOn ? Theme.aqua : Color.white.opacity(isEnabled ? 0.85 : 0.4))
                    .overlay(Circle().strokeBorder(Theme.ink.opacity(isEnabled ? 1 : 0.3), lineWidth: 1.25))
                    .frame(width: Theme.ringSize, height: Theme.ringSize)
            }
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// A small ring with just an icon, for rows in lists.
struct SmallRing: View {
    let icon: String
    let help: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .light))
                .frame(width: 26, height: 26)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(SmallRingStyle())
        .help(help)
        .accessibilityLabel(help)
    }
}

struct SmallRingStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Theme.ink)
            .background {
                Circle()
                    .fill(configuration.isPressed ? Theme.aqua : Color.white.opacity(0.85))
                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 1))
                    .frame(width: 26, height: 26)
            }
    }
}

/// A plain text button with a aqua underline while pressed.
struct WordButton: View {
    let title: String
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.caption(12, weight: .demiBold))
                .padding(.vertical, 6)
                .contentShape(Rectangle())
        }
        .buttonStyle(WordStyle())
        .disabled(!isEnabled)
    }
}

struct WordStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Theme.ink.opacity(isEnabled ? 1 : 0.35))
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(configuration.isPressed ? Theme.aqua : Theme.ink.opacity(isEnabled ? 0.8 : 0.2))
                    .frame(height: configuration.isPressed ? 3 : 1)
            }
    }
}
