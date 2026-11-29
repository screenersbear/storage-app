import SwiftUI

/// Clearance's look: a clean Y2K handheld menu. Icy paper, slate ink, aqua
/// leading, with ice and lavender only in the flat wave bands up top.
/// See docs/DESIGN.md for the thinking behind it.
enum Theme {
    static let paper = Color(red: 0xF3 / 255, green: 0xF7 / 255, blue: 0xFA / 255)
    static let ink = Color(red: 0x31 / 255, green: 0x3D / 255, blue: 0x45 / 255)
    /// The lead colour. Ink text sits on it (5:1), never white.
    static let aqua = Color(red: 0x3C / 255, green: 0xC4 / 255, blue: 0xD8 / 255)
    /// A deeper aqua for thin lines and small marks on paper (4.6:1).
    static let deepAqua = Color(red: 0x0E / 255, green: 0x7C / 255, blue: 0x8C / 255)
    static let ice = Color(red: 0xCF / 255, green: 0xE9 / 255, blue: 0xF3 / 255)
    static let lavender = Color(red: 0xC8 / 255, green: 0xC6 / 255, blue: 0xF0 / 255)
    static let silver = Color(red: 0xC3 / 255, green: 0xCD / 255, blue: 0xD5 / 255)

    /// Ink at a light strength, for tiles, hairlines and quiet text.
    static func ink(_ strength: Double) -> Color { ink.opacity(strength) }

    static let hairline = ink.opacity(0.14)
    static let quietText = ink.opacity(0.72)
    /// Panels: a lighter sheet over the paper with a hairline edge.
    static let panel = Color.white.opacity(0.7)

    /// Display type: rounded and clean, for the wordmark and big numbers.
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold, design: .rounded)
    }

    /// Quiet captions and labels, in the same rounded family.
    static func caption(_ size: CGFloat = 12, weight: CaptionWeight = .regular) -> Font {
        .system(size: size, weight: weight.weight, design: .rounded)
    }

    /// Paths and anything else that should line up character by character.
    static func mono(_ size: CGFloat = 12) -> Font {
        .system(size: size, weight: .regular, design: .monospaced)
    }

    enum CaptionWeight {
        case regular, medium, demiBold
        var weight: Font.Weight {
            switch self {
            case .regular: return .regular
            case .medium: return .medium
            case .demiBold: return .semibold
            }
        }
    }

    /// Quiet capitals for small headers, spaced out a little.
    static func label(_ text: String) -> some View {
        Text(text.uppercased())
            .font(caption(10, weight: .demiBold))
            .tracking(1.6)
            .foregroundStyle(quietText)
    }

    static let gap: CGFloat = 16
    static let ringSize: CGFloat = 36
    static let corner: CGFloat = 14
}

/// A panel sheet: lighter than the paper, rounded, with a hairline edge.
struct PanelBackground: View {
    var body: some View {
        RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
            .fill(Theme.panel)
            .overlay(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1))
    }
}
