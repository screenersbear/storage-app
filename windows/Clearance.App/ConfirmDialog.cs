using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Effects;

namespace Clearance.App;

/// <summary>
/// The one question Clearance asks before anything moves: a small green
/// panel over the window with the total size in big type, and two buttons.
/// Escape or the quiet button says no.
/// </summary>
sealed class ConfirmDialog : Window
{
    bool answer;

    ConfirmDialog(string title, string detail, string yes, string no, bool danger, string? total)
    {
        WindowStyle = WindowStyle.None;
        AllowsTransparency = true;
        Background = Brushes.Transparent;
        ResizeMode = ResizeMode.NoResize;
        SizeToContent = SizeToContent.WidthAndHeight;
        ShowInTaskbar = false;
        Title = title;

        var column = new StackPanel { Width = 460 };
        column.Children.Add(new Border
        {
            Width = 34, Height = 34, CornerRadius = new CornerRadius(17), BorderBrush = Theme.Phosphor, BorderThickness = new Thickness(1.4),
            HorizontalAlignment = HorizontalAlignment.Left, Margin = new Thickness(0, 0, 0, 14),
            Child = new Viewbox { Width = 19, Height = 19, Child = new Canvas { Width = 20, Height = 20, Children = { Ui.Icon(danger ? Ui.Icons.Trash : Ui.Icons.Folder, Theme.Phosphor) } } },
        });
        var heading = Ui.Display(title, 19);
        heading.TextWrapping = TextWrapping.Wrap; heading.TextTrimming = TextTrimming.None;
        column.Children.Add(heading);
        if (total != null)
        {
            var big = Ui.Display(total, 38, Theme.Phosphor);
            big.Margin = new Thickness(0, 10, 0, 0);
            big.Effect = new DropShadowEffect { Color = Theme.PhosphorColor, BlurRadius = 14, ShadowDepth = 0, Opacity = 0.45 };
            column.Children.Add(big);
        }
        var words = Ui.Text(detail, 13, Theme.Muted);
        words.TextWrapping = TextWrapping.Wrap; words.TextTrimming = TextTrimming.None;
        words.Margin = new Thickness(0, 10, 0, 22);
        column.Children.Add(words);

        var buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right };
        var noButton = new PillButton(no, () => Close(false));
        var yesButton = new PillButton(yes, () => Close(true), isOn: true) { Margin = new Thickness(10, 0, 0, 0) };
        buttons.Children.Add(noButton);
        buttons.Children.Add(yesButton);
        column.Children.Add(buttons);

        Content = new Border
        {
            Background = Theme.PanelFill, BorderBrush = Theme.Phosphor, BorderThickness = new Thickness(1.4),
            CornerRadius = new CornerRadius(Theme.Corner), Padding = new Thickness(26, 24, 26, 22), Margin = new Thickness(24),
            Child = column,
            Effect = new DropShadowEffect { Color = Theme.PhosphorColor, BlurRadius = 26, ShadowDepth = 0, Opacity = 0.28 },
        };
        KeyDown += (_, e) =>
        {
            if (e.Key == Key.Escape) Close(false);
            if (e.Key == Key.Enter && !danger) Close(true);
        };
        MouseLeftButtonDown += (_, e) => { if (e.ButtonState == MouseButtonState.Pressed) try { DragMove(); } catch (InvalidOperationException) { } };
        Loaded += (_, _) => noButton.Focus();
    }

    void Close(bool yes) { answer = yes; Close(); }

    /// <summary>Shows the question over the window and waits. True only for the first button.</summary>
    public static bool Ask(Window? owner, string title, string detail, string yes, string no, bool danger, string? total = null)
    {
        var dialog = new ConfirmDialog(title, detail, yes, no, danger, total);
        if (owner is { IsVisible: true })
        {
            dialog.Owner = owner;
            dialog.WindowStartupLocation = WindowStartupLocation.CenterOwner;
        }
        else dialog.WindowStartupLocation = WindowStartupLocation.CenterScreen;
        Shown?.Invoke(dialog);
        dialog.ShowDialog();
        return dialog.answer;
    }

    /// <summary>For the build's screenshots: lets the test run see the dialog while it's open.</summary>
    public static Action<Window>? Shown;
}
