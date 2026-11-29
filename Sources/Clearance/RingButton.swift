import SwiftUI

/// The house button: a glowing phosphor ring with a line icon and a small
/// word under it. It fills with phosphor while pressed, so every click
/// shows. A disabled ring keeps its place, so rows of buttons never shift.
struct RingButton: View {
    let icon: String
    let title: String
    var isEnabled = true
    var isOn = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .regular))
                    .frame(width: Theme.ringSize, height: Theme.ringSize)
                Text(title)
                    .font(Theme.caption(10, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }
            .frame(width: 66)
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
        let lit = configuration.isPressed || isOn
        return configuration.label
            .foregroundStyle(lit ? Theme.onPhosphor : Theme.phosphor)
            .background(alignment: .top) {
                Circle()
                    .fill(lit ? Theme.phosphor : Color.clear)
                    .overlay(Circle().strokeBorder(Theme.phosphor, lineWidth: 1.4))
                    .frame(width: Theme.ringSize, height: Theme.ringSize)
                    .glow(isEnabled, strength: lit ? 1 : 0.6)
            }
            .opacity(isEnabled ? 1 : 0.32)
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
                .font(.system(size: 11, weight: .medium))
                .frame(width: 28, height: 28)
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
            .foregroundStyle(configuration.isPressed ? Theme.onPhosphor : Theme.phosphor)
            .background {
                Circle()
                    .fill(configuration.isPressed ? Theme.phosphor : Color.clear)
                    .overlay(Circle().strokeBorder(Theme.phosphor, lineWidth: 1.2))
                    .frame(width: 28, height: 28)
                    .glow(strength: 0.5)
            }
    }
}

/// A plain text button in phosphor, with an underline that thickens
/// while pressed.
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
            .foregroundStyle(Theme.phosphor.opacity(isEnabled ? 1 : 0.35))
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(configuration.isPressed ? Theme.phosphor : Theme.dim.opacity(isEnabled ? 1 : 0.4))
                    .frame(height: configuration.isPressed ? 3 : 1)
            }
    }
}
