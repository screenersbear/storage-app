import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// The window's rules (windowed mode, Starky 2026-11-29; docs/DESIGN.md, "Windowed mode"): which form the window is
/// in at a size, where the compact button takes it, what a double-click on the bar does, and what the small form's
/// bottom line says. Plain geometry and words, so they are tested on Linux too. Sizes are in points; rectangles have
/// their origin at the bottom left, as AppKit's do.
public enum WindowForm: String, Sendable { case normal, small, full }

public enum DoubleClickAction: Equatable, Sendable { case fill, minimize, nothing }

public enum WindowRules {
    /// The phosphor line all the way round, and the bar on top inside it.
    public static let edge: CGFloat = 2
    public static let bar: CGFloat = 36
    /// The app's page at its smallest, as the window always had it (980 by 640): every tab fits it.
    public static let page = CGSize(width: 980, height: 640)
    /// The one number: any smaller than this, and the window is the small form. It is the page's smallest with the
    /// frame round it, so the page never has to squeeze.
    public static let smallest = CGSize(width: page.width + 2 * edge, height: page.height + 2 * edge + bar)
    public static let normalSize = CGSize(width: 1180 + 2 * edge, height: 760 + 2 * edge + bar)
    /// The small form: a 300 by 300 badge.
    public static let smallSize = CGSize(width: 300, height: 300)
    public static let smallMin = CGSize(width: 260, height: 260)

    public static func form(_ size: CGSize, full: Bool) -> WindowForm {
        if full { return .full }
        return size.width < smallest.width || size.height < smallest.height ? .small : .normal
    }

    /// Where the compact button takes the window: the other form's own size and place if it has kept one, or its
    /// usual size with the top left corner where it is now (it never jumps), kept on the screen.
    public static func toward(_ want: WindowForm, from frame: CGRect, kept: CGRect?, screen: CGRect) -> CGRect {
        let usual = want == .small ? smallSize : normalSize
        let mine = kept.flatMap { form($0.size, full: false) == want ? $0 : nil }
        var to = mine ?? CGRect(x: frame.minX, y: frame.maxY - usual.height, width: usual.width, height: usual.height)
        to.size.width = min(to.width, screen.width)
        to.size.height = min(to.height, screen.height)
        to.origin.x = min(max(to.minX, screen.minX), screen.maxX - to.width)
        to.origin.y = min(max(to.minY, screen.minY), screen.maxY - to.height)
        return to
    }

    /// A double-click on the bar does what his Mac is set to (Desktop & Dock: "Double-click a window's title bar
    /// to"): fill the screen (Zoom and Fill), minimise, or nothing.
    public static func doubleClick(_ action: String?, minimiseOld: Bool) -> DoubleClickAction {
        switch action {
        case "Minimize": return .minimize
        case "None": return .nothing
        case nil: return minimiseOld ? .minimize : .fill
        default: return .fill
        }
    }

    /// The small form's bottom line: what needs him, in words (never colour alone), and which tab a click on it
    /// opens. Low space comes first; then folders growing fast; else all clear.
    public struct Needs: Equatable, Sendable {
        public enum Tab: String, Sendable { case map, growing }
        public var pill: String?        // "Low space" or "Almost full", drawn as a pill
        public var filled: Bool         // the pill is filled when space is tight
        public var words: String        // "2 growing fast", "All clear", or "" beside a pill alone
        public var tab: Tab
    }

    public static func needs(_ capacity: CapacityStatus?, growing: Int) -> Needs {
        let growth = growing > 0 ? "\(growing) growing fast" : ""
        if let capacity, capacity.level != .fine {
            let critical = capacity.level == .critical
            return Needs(pill: critical ? "Almost full" : "Low space", filled: true, words: growth,
                         tab: growing > 0 ? .growing : .map)
        }
        if growing > 0 { return Needs(pill: nil, filled: false, words: growth, tab: .growing) }
        return Needs(pill: nil, filled: false, words: "All clear", tab: .map)
    }

    /// How much of the gauge's arc is lit: the free part, which drains as the drive fills. Never quite nothing, so
    /// the arc still shows where it starts.
    public static func freeArc(_ capacity: CapacityStatus?) -> Double {
        guard let capacity, capacity.total > 0 else { return 0.01 }
        return max(min(Double(capacity.free) / Double(capacity.total), 1), 0.01)
    }
}
