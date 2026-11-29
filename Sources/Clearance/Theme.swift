import SwiftUI

/// Clearance's look: a glowing phosphor-green readout on deep green, like a
/// HUD from a late-90s anime, drawn with curves: contour lines, rings, a
/// warped wire grid and dashed connectors. One green family only.
/// See docs/DESIGN.md for the thinking behind it.
enum Theme {
    private static func hex(_ value: Int) -> Color {
        Color(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
              blue: Double(value & 0xFF) / 255)
    }

    /// The window's ground: near-black green.
    static let ground = hex(0x06120C)
    /// Panels: a step lighter than the ground.
    static let panelFill = hex(0x0A1C13)
    /// Tiles on the map.
    static let tile = hex(0x0B1F15)
    /// A picked tile: lit from inside.
    static let litTile = hex(0x16361F)
    /// The lead colour: phosphor green. Lines, marks, and fills for what's on.
    static let phosphor = hex(0xB8F36B)
    /// Quiet green for contours and inactive lines.
    static let dim = hex(0x3F7A47)
    /// Faint green for hairlines and the backdrop grid.
    static let faint = hex(0x1E4128)
    /// Body text: pale green-white (about 16:1 on the ground).
    static let text = hex(0xDDFFC2)
    /// Quiet text (about 7:1 on the ground).
    static let muted = hex(0x86AE88)
    /// Pale fill for a picked tile's label.
    static let pale = hex(0xC4EEA0)
    /// Text that sits on a phosphor or pale fill.
    static let onPhosphor = hex(0x0B2A16)

    // Older names, kept so every view reads the new colours.
    static let paper = ground
    static let ink = text
    static let aqua = phosphor
    static let deepAqua = phosphor
    static func ink(_ strength: Double) -> Color { text.opacity(strength) }
    static let hairline = faint
    static let quietText = muted
    static let panel = panelFill

    /// Display type: wide and clean, for the wordmark and big numbers.
    static func display(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .default).width(.expanded)
    }

    /// Body captions and names.
    static func caption(_ size: CGFloat = 12, weight: CaptionWeight = .regular) -> Font {
        .system(size: size, weight: weight.weight, design: .default)
    }

    /// Paths, sizes, and the small spaced-out labels: readout type.
    static func mono(_ size: CGFloat = 12, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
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

    /// Spaced-out readout capitals for small headers.
    static func label(_ text: String) -> some View {
        Text(text.uppercased())
            .font(mono(10, weight: .semibold))
            .tracking(2)
            .foregroundStyle(muted)
    }

    static let gap: CGFloat = 16
    static let ringSize: CGFloat = 36
    static let corner: CGFloat = 18
}

extension View {
    /// The phosphor glow: a tight halo and a wide soft one, in the line's
    /// own green. Used on lines and marks, never behind body text.
    func glow(_ isOn: Bool = true, strength: Double = 1) -> some View {
        self
            .shadow(color: Theme.phosphor.opacity(isOn ? 0.55 * strength : 0), radius: 3)
            .shadow(color: Theme.phosphor.opacity(isOn ? 0.28 * strength : 0), radius: 10)
    }
}

/// A panel: a step lighter than the ground, rounded, with a faint green edge.
struct PanelBackground: View {
    var body: some View {
        RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
            .fill(Theme.panelFill)
            .overlay(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                .strokeBorder(Theme.faint, lineWidth: 1.2))
    }
}

/// A rounded pill label: outlined, or filled phosphor with dark text.
struct Pill: View {
    let text: String
    var filled = false
    var size: CGFloat = 10

    var body: some View {
        Text(text.uppercased())
            .font(Theme.mono(size, weight: .semibold))
            .tracking(1.6)
            .foregroundStyle(filled ? Theme.onPhosphor : Theme.phosphor)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(Capsule().fill(filled ? Theme.phosphor : Color.clear))
            .overlay(Capsule().strokeBorder(Theme.phosphor, lineWidth: 1.2))
            .glow(strength: filled ? 0.7 : 0.5)
    }
}
