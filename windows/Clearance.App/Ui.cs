using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using Shape = System.Windows.Shapes;

namespace Clearance.App;

/// <summary>Small builders for text, labels and panels, so each view stays short.</summary>
static class Ui
{
    /// <summary>Thin line icons, one even stroke, drawn in a 20 by 20 box.</summary>
    public static class Icons
    {
        public const string Up = "M10,15 L10,5 M5.5,9.5 L10,5 L14.5,9.5";
        public const string Reveal = "M6,14 L14,6 M8,6 L14,6 L14,12";
        public const string Trash = "M5,6.5 L15,6.5 M8,6.5 L8,4.8 L12,4.8 L12,6.5 M6.5,6.5 L7.2,15.5 L12.8,15.5 L13.5,6.5 M9,9 L9,13 M11,9 L11,13";
        public const string Rescan = "M14.5,7.5 A5.2,5.2 0 1 0 15.2,11 M14.8,4.5 L14.8,7.8 L11.5,7.8";
        public const string Copy = "M7.5,7.5 L14,7.5 L14,15.5 L7.5,15.5 Z M5.5,13 L5.5,4.5 L12,4.5";
        public const string Pdf = "M6,4 L11.5,4 L14.5,7 L14.5,16 L6,16 Z M11.5,4 L11.5,7 L14.5,7 M8,10.5 L12.5,10.5 M8,13 L12.5,13";
        public const string Table = "M4.5,5.5 L15.5,5.5 L15.5,14.5 L4.5,14.5 Z M4.5,8.5 L15.5,8.5 M4.5,11.5 L15.5,11.5 M8.2,5.5 L8.2,14.5 M11.8,5.5 L11.8,14.5";
        public const string Stop = "M6.5,6.5 L13.5,6.5 L13.5,13.5 L6.5,13.5 Z";
        public const string Find = "M12.4,12.4 L15.8,15.8 M13.4,8.8 A4.6,4.6 0 1 1 4.2,8.8 A4.6,4.6 0 1 1 13.4,8.8";
        public const string Folder = "M4,6 L8,6 L9.5,7.5 L16,7.5 L16,15 L4,15 Z";
        public const string File = "M6,4 L11.5,4 L14.5,7 L14.5,16 L6,16 Z M11.5,4 L11.5,7 L14.5,7";
        public const string Pick = "M4.5,4.5 L8.5,4.5 L8.5,8.5 L4.5,8.5 Z M11.5,4.5 L15.5,4.5 L15.5,8.5 L11.5,8.5 Z M4.5,11.5 L8.5,11.5 L8.5,15.5 L4.5,15.5 Z M11.5,11.5 L15.5,11.5 L15.5,15.5 L11.5,15.5 Z";
        public const string Unpick = "M4.5,4.5 L15.5,4.5 L15.5,15.5 L4.5,15.5 Z M7.5,7.5 L12.5,12.5 M12.5,7.5 L7.5,12.5";
        public const string Export = "M10,4 L10,12 M6.5,7.5 L10,4 L13.5,7.5 M5,10.5 L5,15.5 L15,15.5 L15,10.5";
    }

    public static TextBlock Text(string text, double size = 13, Brush? color = null, FontWeight? weight = null,
                                 FontFamily? family = null)
    {
        return new TextBlock
        {
            Text = text, FontSize = size, Foreground = color ?? Theme.Text, FontWeight = weight ?? FontWeights.Normal,
            FontFamily = family ?? Theme.Caption, TextTrimming = TextTrimming.CharacterEllipsis,
            VerticalAlignment = VerticalAlignment.Center,
        };
    }

    public static TextBlock Mono(string text, double size = 12, Brush? color = null, FontWeight? weight = null) =>
        Text(text, size, color ?? Theme.Muted, weight, Theme.Mono);

    public static TextBlock Display(string text, double size, Brush? color = null, FontWeight? weight = null) =>
        Text(text, size, color, weight ?? FontWeights.SemiBold, Theme.Display);

    /// <summary>Spaced-out readout capitals for small headers.</summary>
    public static TextBlock Label(string text, Brush? color = null)
    {
        var block = Mono(text.ToUpperInvariant(), 10.5, color ?? Theme.Muted, FontWeights.SemiBold);
        block.Text = string.Join("\u2009", block.Text.ToCharArray());   // thin spaces, like letter spacing
        return block;
    }

    /// <summary>A rounded outlined or filled pill with a label in it.</summary>
    public static Border Pill(string text, bool filled = false)
    {
        var label = Label(text, filled ? Theme.OnPhosphor : Theme.Phosphor);
        return new Border
        {
            Child = label, CornerRadius = new CornerRadius(20), BorderThickness = new Thickness(1.3),
            BorderBrush = Theme.Phosphor, Background = filled ? Theme.Phosphor : Theme.Clear,
            Padding = new Thickness(12, 3, 12, 4), VerticalAlignment = VerticalAlignment.Center,
            HorizontalAlignment = HorizontalAlignment.Left,
        };
    }

    /// <summary>A panel: a step lighter than the ground, rounded, with a faint green edge.</summary>
    public static Border Panel(UIElement? child = null, Thickness? padding = null) => new()
    {
        Child = child, Background = Theme.PanelFill, BorderBrush = Theme.Faint, BorderThickness = new Thickness(1.2),
        CornerRadius = new CornerRadius(Theme.Corner), Padding = padding ?? new Thickness(0), ClipToBounds = true,
    };

    /// <summary>A line icon as a shape.</summary>
    public static Shape.Path Icon(string data, Brush color, double size = 20, double stroke = 1.4) => new()
    {
        Data = Geometry.Parse(data), Stroke = color, StrokeThickness = stroke, Width = size, Height = size,
        Stretch = Stretch.None, StrokeStartLineCap = PenLineCap.Round, StrokeEndLineCap = PenLineCap.Round,
        StrokeLineJoin = PenLineJoin.Round, SnapsToDevicePixels = false,
        RenderTransform = new ScaleTransform(size / 20, size / 20),
    };

    /// <summary>A thin progress track with a lit share of it.</summary>
    public static Grid Bar(double share, double width, double height = 3)
    {
        var grid = new Grid { Width = width, Height = height, HorizontalAlignment = HorizontalAlignment.Left };
        grid.Children.Add(new Border { Background = Theme.Faint, CornerRadius = new CornerRadius(height / 2) });
        grid.Children.Add(new Border
        {
            Background = Theme.Phosphor, CornerRadius = new CornerRadius(height / 2), HorizontalAlignment = HorizontalAlignment.Left,
            Width = Math.Max(width * Math.Clamp(share, 0, 1), height),
        });
        return grid;
    }

    /// <summary>A faint hairline.</summary>
    public static Border Rule() => new() { Height = 1, Background = Theme.Faint, Margin = new Thickness(0, 6, 0, 6) };

    public static StackPanel Row(params UIElement[] items)
    {
        var row = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
        foreach (var item in items) row.Children.Add(item);
        return row;
    }

    public static StackPanel Column(params UIElement[] items)
    {
        var column = new StackPanel { Orientation = Orientation.Vertical };
        foreach (var item in items) column.Children.Add(item);
        return column;
    }

    public static T With<T>(this T element, Thickness margin) where T : FrameworkElement
    {
        element.Margin = margin;
        return element;
    }

    public static string Ago(DateTime? when)
    {
        if (when is not { } at) return "not scanned yet";
        var gap = DateTime.Now - at;
        if (gap.TotalSeconds < 60) return $"{Math.Max((int)gap.TotalSeconds, 1)} seconds ago";
        if (gap.TotalMinutes < 60) return (int)gap.TotalMinutes == 1 ? "1 minute ago" : $"{(int)gap.TotalMinutes} minutes ago";
        if (gap.TotalHours < 24) return (int)gap.TotalHours == 1 ? "1 hour ago" : $"{(int)gap.TotalHours} hours ago";
        return at.ToString("MMM d", System.Globalization.CultureInfo.InvariantCulture);
    }
}
