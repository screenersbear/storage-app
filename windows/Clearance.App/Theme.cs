using System.Windows;
using System.Windows.Media;

namespace Clearance.App;

/// <summary>
/// Clearance's look, the same as the Mac app: a glowing phosphor-green
/// readout on deep green, drawn with curves (contour lines, rings, a warped
/// wire grid). One green family only. See docs/DESIGN.md.
/// </summary>
static class Theme
{
    static SolidColorBrush Brush(uint rgb, double opacity = 1)
    {
        var b = new SolidColorBrush(Color.FromRgb((byte)(rgb >> 16), (byte)(rgb >> 8), (byte)rgb)) { Opacity = opacity };
        b.Freeze();
        return b;
    }

    public static Color ColorOf(uint rgb) => Color.FromRgb((byte)(rgb >> 16), (byte)(rgb >> 8), (byte)rgb);

    /// <summary>The window's ground: near-black green.</summary>
    public static readonly SolidColorBrush Ground = Brush(0x06120C);
    /// <summary>Panels: a step lighter than the ground.</summary>
    public static readonly SolidColorBrush PanelFill = Brush(0x0A1C13);
    public static readonly SolidColorBrush Tile = Brush(0x0B1F15);
    /// <summary>A picked tile: lit from inside.</summary>
    public static readonly SolidColorBrush LitTile = Brush(0x16361F);
    /// <summary>The lead colour: phosphor green, for lines, marks and what's on.</summary>
    public static readonly SolidColorBrush Phosphor = Brush(0xB8F36B);
    public static readonly Color PhosphorColor = ColorOf(0xB8F36B);
    /// <summary>Quiet green for contours and inactive lines.</summary>
    public static readonly SolidColorBrush Dim = Brush(0x3F7A47);
    /// <summary>Faint green for hairlines and the backdrop grid.</summary>
    public static readonly SolidColorBrush Faint = Brush(0x1E4128);
    /// <summary>Body text: pale green-white.</summary>
    public static readonly SolidColorBrush Text = Brush(0xDDFFC2);
    /// <summary>Quiet text.</summary>
    public static readonly SolidColorBrush Muted = Brush(0x86AE88);
    /// <summary>Pale fill for a picked tile's label.</summary>
    public static readonly SolidColorBrush Pale = Brush(0xC4EEA0);
    /// <summary>Text that sits on a phosphor or pale fill.</summary>
    public static readonly SolidColorBrush OnPhosphor = Brush(0x0B2A16);
    public static readonly SolidColorBrush GlowSoft = Brush(0xB8F36B, 0.22);
    public static readonly SolidColorBrush Clear = Brushes.Transparent;

    /// <summary>Wide display type for the wordmark and big numbers.</summary>
    public static readonly FontFamily Display = new("Bahnschrift, Segoe UI Variable Display, Segoe UI");
    /// <summary>Body captions and names.</summary>
    public static readonly FontFamily Caption = new("Segoe UI Variable Text, Segoe UI");
    /// <summary>Paths, sizes and the small spaced-out labels: readout type.</summary>
    public static readonly FontFamily Mono = new("Cascadia Mono, Consolas");

    public const double Gap = 16;
    public const double Corner = 18;

    /// <summary>The soft halo around glowing lines: a wide faint copy under the line.</summary>
    public static Pen GlowPen(double width, double opacity = 0.18)
    {
        var pen = new Pen(new SolidColorBrush(PhosphorColor) { Opacity = opacity }, width) { LineJoin = PenLineJoin.Round };
        pen.Freeze();
        return pen;
    }

    public static Pen Line(Brush brush, double width, double dash = 0)
    {
        var pen = new Pen(brush, width) { LineJoin = PenLineJoin.Round, StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round };
        if (dash > 0) pen.DashStyle = new DashStyle(new[] { dash, dash * 0.8 }, 0);
        pen.Freeze();
        return pen;
    }

    /// <summary>True when Windows' "Animation effects" is on.</summary>
    public static bool MotionOn => SystemParameters.ClientAreaAnimation && Environment.GetEnvironmentVariable("CLEARANCE_STILL") != "1";
}
