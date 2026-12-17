using System.Windows;
using System.Windows.Controls;
using System.Windows.Automation;
using System.Windows.Input;
using System.Windows.Media;

namespace Clearance.App;

/// <summary>
/// A ring button: a thin circle with a line icon, and its name under it.
/// Hover lights the ring, a press fills it for a moment, and a dimmed
/// button keeps its place so rows never shift.
/// </summary>
sealed class RingButton : StackPanel
{
    readonly Border ring;
    readonly System.Windows.Shapes.Path icon;
    readonly TextBlock caption;
    readonly Action action;

    public RingButton(string iconData, string title, Action action, double size = 38, bool showTitle = true)
    {
        this.action = action;
        Orientation = Orientation.Vertical;
        Focusable = true;
        Cursor = Cursors.Hand;
        icon = Ui.Icon(iconData, Theme.Phosphor);
        ring = new Border
        {
            Width = size, Height = size, CornerRadius = new CornerRadius(size / 2), BorderBrush = Theme.Phosphor,
            BorderThickness = new Thickness(1.4), Background = Theme.Clear, Child = new Viewbox { Child = new Canvas { Width = 20, Height = 20, Children = { icon } }, Width = size * 0.55, Height = size * 0.55 },
            HorizontalAlignment = HorizontalAlignment.Center,
        };
        caption = Ui.Text(title, 11.5, Theme.Text, FontWeights.SemiBold);
        caption.HorizontalAlignment = HorizontalAlignment.Center;
        caption.Margin = new Thickness(0, 5, 0, 0);
        Children.Add(ring);
        if (showTitle) Children.Add(caption);
        ToolTip = title;
        AutomationProperties.SetName(this, title);
        MouseEnter += (_, _) => Paint();
        MouseLeave += (_, _) => Paint();
        MouseLeftButtonDown += (_, e) => { if (IsEnabled) { ring.Background = Theme.Phosphor; icon.Stroke = Theme.OnPhosphor; e.Handled = true; } };
        MouseLeftButtonUp += (_, e) => { if (IsEnabled && IsMouseOver) Fire(); Paint(); e.Handled = true; };
        KeyDown += (_, e) => { if (e.Key is Key.Enter or Key.Space) { Fire(); e.Handled = true; } };
        IsEnabledChanged += (_, _) => Paint();
        Paint();
    }

    protected override System.Windows.Automation.Peers.AutomationPeer OnCreateAutomationPeer() => new ClickPeer(this, Fire);

    void Fire()
    {
        if (!IsEnabled) return;
        action();
    }

    void Paint()
    {
        var on = IsEnabled;
        ring.BorderBrush = on ? Theme.Phosphor : Theme.Dim;
        ring.Background = on && IsMouseOver ? Theme.GlowSoft : Theme.Clear;
        ring.BorderThickness = new Thickness(on && IsMouseOver ? 2 : 1.4);
        icon.Stroke = on ? Theme.Phosphor : Theme.Dim;
        caption.Foreground = on ? Theme.Text : Theme.Dim;
    }
}

/// <summary>A pill-shaped button with words: outlined, or filled when it's the one that's on.</summary>
sealed class PillButton : Border
{
    readonly TextBlock label;
    readonly Action action;
    bool isOn;

    public PillButton(string text, Action action, bool isOn = false)
    {
        this.action = action;
        label = Ui.Label(text, Theme.Phosphor);
        label.FontSize = 11;
        Child = label;
        CornerRadius = new CornerRadius(20);
        BorderThickness = new Thickness(1.4);
        Padding = new Thickness(16, 6, 16, 7);
        Cursor = Cursors.Hand;
        Focusable = true;
        AutomationProperties.SetName(this, text);
        MouseEnter += (_, _) => Paint();
        MouseLeave += (_, _) => Paint();
        MouseLeftButtonDown += (_, e) => { Background = Theme.Pale; e.Handled = true; };
        MouseLeftButtonUp += (_, e) => { if (IsMouseOver && IsEnabled) action(); Paint(); e.Handled = true; };
        KeyDown += (_, e) => { if (e.Key is Key.Enter or Key.Space && IsEnabled) { action(); e.Handled = true; } };
        IsEnabledChanged += (_, _) => Paint();
        IsOn = isOn;
    }

    protected override System.Windows.Automation.Peers.AutomationPeer OnCreateAutomationPeer() =>
        new ClickPeer(this, () => { if (IsEnabled) action(); });

    public string Text { set { label.Text = string.Join("\u2009", value.ToUpperInvariant().ToCharArray()); AutomationProperties.SetName(this, value); } }

    public bool IsOn { get => isOn; set { isOn = value; Paint(); } }

    void Paint()
    {
        var hover = IsMouseOver && IsEnabled;
        Background = isOn ? Theme.Phosphor : hover ? Theme.GlowSoft : Theme.Clear;
        BorderBrush = IsEnabled ? Theme.Phosphor : Theme.Dim;
        label.Foreground = isOn ? Theme.OnPhosphor : IsEnabled ? Theme.Phosphor : Theme.Dim;
    }
}

/// <summary>A pill with a chevron and plain words, for the place being looked at (opens a menu).</summary>
sealed class MenuPill : Border
{
    readonly TextBlock label;
    readonly Action action;

    public MenuPill(Action action)
    {
        this.action = action;
        label = Ui.Text("", 13.5, Theme.Text, FontWeights.SemiBold);
        label.MaxWidth = 260;
        var chevron = Ui.Icon("M6,8 L10,12 L14,8", Theme.Phosphor, 16, 1.8);
        chevron.Margin = new Thickness(0, 0, 6, 0);
        Child = Ui.Row(chevron, label);
        CornerRadius = new CornerRadius(20);
        BorderThickness = new Thickness(1.4);
        BorderBrush = Theme.Phosphor;
        Padding = new Thickness(12, 5, 16, 6);
        VerticalAlignment = VerticalAlignment.Center;
        Cursor = Cursors.Hand;
        Focusable = true;
        MouseEnter += (_, _) => Background = Theme.GlowSoft;
        MouseLeave += (_, _) => Background = Theme.Clear;
        MouseLeftButtonDown += (_, e) => { Background = Theme.LitTile; e.Handled = true; };
        MouseLeftButtonUp += (_, e) => { Background = IsMouseOver ? Theme.GlowSoft : Theme.Clear; if (IsMouseOver) action(); e.Handled = true; };
        KeyDown += (_, e) => { if (e.Key is Key.Enter or Key.Space) { action(); e.Handled = true; } };
        Background = Theme.Clear;
    }

    public string Text { get => label.Text; set => label.Text = value; }

    protected override System.Windows.Automation.Peers.AutomationPeer OnCreateAutomationPeer() => new ClickPeer(this, action);
}
