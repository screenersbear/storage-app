import SwiftUI

/// Clearance's look: near-white paper, dark ink, and mango leading.
/// See docs/DESIGN.md for the thinking behind it.
enum Theme {
    static let paper = Color(red: 0xFA / 255, green: 0xFA / 255, blue: 0xF7 / 255)
    static let ink = Color(red: 0x31 / 255, green: 0x3D / 255, blue: 0x45 / 255)
    static let mango = Color(red: 0xFF / 255, green: 0xD1 / 255, blue: 0x00 / 255)

    /// Ink at a light strength, for tiles, hairlines and quiet text.
    static func ink(_ strength: Double) -> Color { ink.opacity(strength) }

    static let hairline = ink.opacity(0.18)
    static let quietText = ink.opacity(0.72)

    /// Display type: heavy and condensed, for the wordmark and big numbers.
    static func display(_ size: CGFloat) -> Font {
        .custom("Futura-CondensedExtraBold", size: size)
    }

    /// Quiet captions and labels.
    static func caption(_ size: CGFloat = 12, weight: CaptionWeight = .regular) -> Font {
        .custom(weight.fontName, size: size)
    }

    /// Paths and anything else that should line up character by character.
    static func mono(_ size: CGFloat = 12) -> Font {
        .system(size: size, weight: .regular, design: .monospaced)
    }

    enum CaptionWeight {
        case regular, medium, demiBold
        var fontName: String {
            switch self {
            case .regular: return "AvenirNext-Regular"
            case .medium: return "AvenirNext-Medium"
            case .demiBold: return "AvenirNext-DemiBold"
            }
        }
    }

    /// Quiet capitals for small headers, spaced out a little.
    static func label(_ text: String) -> some View {
        Text(text.uppercased())
            .font(caption(11, weight: .demiBold))
            .tracking(1.2)
            .foregroundStyle(quietText)
    }

    static let gap: CGFloat = 16
    static let ringSize: CGFloat = 36
}
