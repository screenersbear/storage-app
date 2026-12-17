using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Effects;

namespace Clearance.App;

/// <summary>
/// What fills the page while a scan runs (or before the first one): the
/// count of what's been read so far, a shimmering bar, the folder it's in
/// now, and Stop.
/// </summary>
sealed class ScanningView : Border
{
    readonly Model model;
    readonly TextBlock title, bytes, count, where;
    readonly Border shimmer;
    readonly Grid track;
    readonly RingButton stop, start;
    readonly TranslateTransform slide = new();

    public ScanningView(Model model)
    {
        this.model = model;
        Background = Theme.PanelFill; BorderBrush = Theme.Faint; BorderThickness = new Thickness(1.2);
        CornerRadius = new CornerRadius(Theme.Corner);
        title = Ui.Label("Scanning");
        bytes = Ui.Display("", 54, Theme.Phosphor);
        bytes.Effect = new DropShadowEffect { Color = Theme.PhosphorColor, BlurRadius = 16, ShadowDepth = 0, Opacity = 0.45 };
        bytes.Margin = new Thickness(0, 10, 0, 0);
        count = Ui.Mono("", 13);
        track = new Grid { Width = 420, Height = 4, Margin = new Thickness(0, 22, 0, 14), ClipToBounds = true, HorizontalAlignment = HorizontalAlignment.Left };
        track.Children.Add(new Border { Background = Theme.Faint, CornerRadius = new CornerRadius(2) });
        shimmer = new Border
        {
            Width = 120, CornerRadius = new CornerRadius(2), HorizontalAlignment = HorizontalAlignment.Left, RenderTransform = slide,
            Background = new LinearGradientBrush(new GradientStopCollection
            {
                new(Color.FromArgb(0, 0xB8, 0xF3, 0x6B), 0), new(Theme.PhosphorColor, 0.5), new(Color.FromArgb(0, 0xB8, 0xF3, 0x6B), 1),
            }, 0),
        };
        track.Children.Add(shimmer);
        where = Ui.Mono("", 12);
        where.MaxWidth = 560;
        stop = new RingButton(Ui.Icons.Stop, "Stop", () => model.StopScan()) { HorizontalAlignment = HorizontalAlignment.Left, Margin = new Thickness(0, 24, 0, 0) };
        start = new RingButton(Ui.Icons.Rescan, "Scan", () => model.Scan()) { HorizontalAlignment = HorizontalAlignment.Left, Margin = new Thickness(0, 24, 0, 0) };
        var column = Ui.Column(title, bytes, count, track, where, stop, start);
        column.HorizontalAlignment = HorizontalAlignment.Center;
        column.VerticalAlignment = VerticalAlignment.Center;
        var grid = new Grid();
        grid.Children.Add(new ClearMark(9, 300) { Opacity = 0.08, HorizontalAlignment = HorizontalAlignment.Right, VerticalAlignment = VerticalAlignment.Bottom, Margin = new Thickness(0, 0, -60, -80) });
        grid.Children.Add(column);
        Child = grid;
        ClipToBounds = true;
        IsVisibleChanged += (_, _) => Animate(IsVisible);
    }

    void Animate(bool on)
    {
        CompositionTarget.Rendering -= Slide;
        if (on && Theme.MotionOn) CompositionTarget.Rendering += Slide;
        else slide.X = (track.Width - shimmer.Width) / 2;
    }

    void Slide(object? sender, EventArgs e)
    {
        var t = (Environment.TickCount64 % 1800) / 1800.0;
        slide.X = -shimmer.Width + t * (track.Width + shimmer.Width);
    }

    public void Update()
    {
        var scanning = model.Phase == Phase.Scanning;
        title.Text = string.Join("\u2009", (scanning ? "SCANNING " + (model.Root ?? "") : "READY TO SCAN").ToCharArray());
        var p = model.Progress;
        bytes.Text = scanning ? SizeFormat.Text(p?.Bytes ?? 0) : model.Root ?? "";
        count.Text = scanning ? $"{SizeFormat.Items(p?.Items ?? 0)} read so far" : "Clearance reads every folder it's allowed to and maps what takes the space.";
        where.Text = scanning ? p?.CurrentPath ?? "" : "";
        track.Visibility = scanning ? Visibility.Visible : Visibility.Collapsed;
        stop.Visibility = scanning ? Visibility.Visible : Visibility.Collapsed;
        start.Visibility = scanning ? Visibility.Collapsed : Visibility.Visible;
    }
}
