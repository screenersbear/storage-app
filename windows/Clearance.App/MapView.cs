using System.Globalization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;

namespace Clearance.App;

/// <summary>
/// The size map. Each tile is a folder or file inside the folder you're in,
/// sized by its space on disk. Folders are glowing contour maps (bigger
/// folders get more lines), big files are halftone dots, and the bundle of
/// smaller items is hatched. Click picks, double-click opens a folder,
/// right-click offers Open, Show in Explorer and Move to Recycle Bin.
/// Paths never go on the map: they're in the bar at the bottom.
/// </summary>
sealed class MapView : FrameworkElement
{
    const double Inset = 4;
    readonly Model model;
    List<(Node? Node, Rect Rect)> tiles = new();
    Node? hover, bloomFor;
    double bloom = 1;
    DateTime bloomStart;

    public MapView(Model model)
    {
        this.model = model;
        Focusable = true;
        ClipToBounds = true;
        MouseMove += (_, e) => { var n = HitNode(e.GetPosition(this), out var unused); if (n != hover) { hover = n; InvalidateVisual(); } };
        MouseLeave += (_, _) => { hover = null; InvalidateVisual(); };
        MouseLeftButtonDown += (_, e) => Click(e);
        MouseRightButtonUp += (_, e) => Menu(e);
        MouseMove += (_, e) => Hint(e.GetPosition(this));
        ToolTipService.SetInitialShowDelay(this, 250);
        Cursor = Cursors.Hand;
    }

    /// <summary>Where a node's tile is, for the dashed line from the map to its row.</summary>
    public Rect? RectOf(Node node)
    {
        foreach (var (n, rect) in tiles) if (n == node) return rect;
        return null;
    }

    public void Refresh()
    {
        if (model.Picked != bloomFor)
        {
            bloomFor = model.Picked;
            if (bloomFor != null && Theme.MotionOn)
            {
                bloom = 0; bloomStart = DateTime.Now;
                CompositionTarget.Rendering -= Bloom; CompositionTarget.Rendering += Bloom;
            }
        }
        InvalidateVisual();
    }

    void Bloom(object? sender, EventArgs e)
    {
        var t = Math.Min((DateTime.Now - bloomStart).TotalSeconds / 0.45, 1);
        bloom = 1 - Math.Pow(1 - t, 3);
        InvalidateVisual();
        if (t >= 1) CompositionTarget.Rendering -= Bloom;
    }

    Node? HitNode(Point p, out bool hitRest)
    {
        hitRest = false;
        foreach (var (node, rect) in tiles)
            if (rect.Contains(p)) { hitRest = node == null; return node; }
        return null;
    }

    void Click(MouseButtonEventArgs e)
    {
        Focus();
        var node = HitNode(e.GetPosition(this), out var rest);
        if (rest)
        {
            model.Flash("Everything else: the items too small to show on their own. They're in the list on the right");
            return;
        }
        if (node == null) { model.Pick(null); return; }
        if (e.ClickCount >= 2)
        {
            if (node.IsFolder && node.Children.Count > 0) model.Open(node);
            else Native.Open(node.Path);
        }
        else if (node != model.Picked) model.Pick(node);
        e.Handled = true;
    }

    string? hint;

    /// <summary>A tooltip with the name and size of the tile under the pointer, so small tiles can still be read.</summary>
    void Hint(Point p)
    {
        var node = HitNode(p, out var rest);
        var text = rest ? "Everything else: items too small to show" : node == null ? null
            : $"{(node.Kind == NodeKind.SmallFiles ? "Smaller files" : node.Name)}  \u00b7  {SizeFormat.Text(node.Allocated)}";
        if (text == hint) return;
        hint = text;
        if (ToolTip is System.Windows.Controls.ToolTip open) open.IsOpen = false;
        ToolTip = text == null ? null : new System.Windows.Controls.ToolTip { Content = text };
    }

    void Menu(MouseButtonEventArgs e)
    {
        var node = HitNode(e.GetPosition(this), out _);
        if (node == null || node.Kind == NodeKind.SmallFiles) return;
        if (node != model.Picked) model.Pick(node);
        TileMenu.Show(model, node, this);
        e.Handled = true;
    }

    protected override void OnRender(DrawingContext dc)
    {
        dc.DrawRectangle(Brushes.Transparent, null, new Rect(0, 0, ActualWidth, ActualHeight));
        tiles = new();
        var focus = model.Focus;
        if (focus == null || ActualWidth < 20 || ActualHeight < 20) return;
        var items = focus.Children.Where(c => c.Allocated > 0).Select(c => ((Node?)c, (double)c.Allocated));
        var limited = Treemap.Limit<Node?>(items, 60, 0.002, null);
        if (limited.Count == 0)
        {
            var empty = Words(focus.Children.Count == 0 ? "This folder is empty" : "Nothing here takes space on disk", 14, Theme.Muted, Theme.Caption);
            dc.DrawText(empty, new Point((ActualWidth - empty.Width) / 2, (ActualHeight - empty.Height) / 2));
            return;
        }
        foreach (var tile in Treemap.Layout(limited, new MapRect(0, 0, ActualWidth, ActualHeight)))
            tiles.Add((tile.Id, new Rect(tile.Rect.X, tile.Rect.Y, tile.Rect.Width, tile.Rect.Height)));
        var largest = Math.Max(focus.Children.Max(c => c.Allocated), 1);
        var restSize = (long)limited.Where(t => t.Id == null).Sum(t => t.Value);
        foreach (var (node, rect) in tiles) DrawTile(dc, node, rect, largest, restSize);
    }

    void DrawTile(DrawingContext dc, Node? node, Rect cell, long largest, long restSize)
    {
        var r = new Rect(cell.X + Inset, cell.Y + Inset, Math.Max(cell.Width - Inset * 2, 0), Math.Max(cell.Height - Inset * 2, 0));
        if (r.Width < 5 || r.Height < 5) { dc.DrawRectangle(Theme.Dim, null, r); return; }
        var picked = node != null && node == model.Picked;
        var hovered = node == hover && !picked;
        var corner = Math.Min(12, Math.Min(r.Width, r.Height) / 3);
        var bundle = node == null || node.Kind == NodeKind.SmallFiles;
        if (picked) dc.DrawRoundedRectangle(null, Theme.GlowPen(10, 0.3 * bloom), r, corner, corner);
        dc.DrawRoundedRectangle(picked ? Theme.LitTile : Theme.Tile, null, r, corner, corner);

        dc.PushClip(new RectangleGeometry(r, corner, corner));
        if (bundle) Hatch(dc, r);
        else if (node!.IsFolder) Contours(dc, r, corner, Treemap.ContourCount(node.Allocated, largest), picked);
        else Halftone(dc, r, picked);
        dc.Pop();

        var edge = bundle ? Theme.Line(Theme.Dim, 1.3, 4) : Theme.Line(Theme.Phosphor, picked ? 2.2 : hovered ? 2 : 1.3);
        dc.DrawRoundedRectangle(null, edge, r, corner, corner);

        if (r.Width > 40 && r.Height > 32 && !bundle)
        {
            var c = new Point(r.Right - 12, r.Top + 12);
            dc.DrawEllipse(picked ? Theme.Phosphor : Theme.Tile, Theme.Line(Theme.Phosphor, 1.2), c, 4.5, 4.5);
            dc.DrawEllipse(picked ? Theme.OnPhosphor : Theme.Phosphor, null, c, 1.8, 1.8);
        }
        if (r.Width > 64 && r.Height > 42) Label(dc, node, r, picked, restSize);
    }

    void Label(DrawingContext dc, Node? node, Rect r, bool picked, long restSize)
    {
        var name = node == null ? "Everything else" : node.Kind == NodeKind.SmallFiles ? "Smaller files" : node.Name;
        var size = SizeFormat.Text(node?.Allocated ?? restSize);
        var room = r.Width - 40;
        var title = Words(name, 13, picked ? Theme.OnPhosphor : Theme.Text, Theme.Caption, FontWeights.SemiBold, room);
        var sub = Words(size, 11, picked ? Theme.OnPhosphor : Theme.Muted, Theme.Mono, FontWeights.Normal);
        // A label cut down to "Vi\u2026 / 33\u2026" says nothing: leave narrow tiles to the hover tip instead.
        if (sub.Width > room || Words(name, 13, Theme.Text, Theme.Caption, FontWeights.SemiBold).Width > room * 1.8 && room < 90) return;
        var width = Math.Max(title.WidthIncludingTrailingWhitespace, sub.Width) + 14;
        var back = new Rect(r.X + 7, r.Y + 7, Math.Min(width, r.Width - 30), title.Height + sub.Height + 8);
        dc.DrawRoundedRectangle(picked ? Theme.Pale : Theme.Tile, null, back, 6, 6);
        dc.DrawText(title, new Point(back.X + 7, back.Y + 3));
        dc.DrawText(sub, new Point(back.X + 7, back.Y + 4 + title.Height));
    }

    /// <summary>Rounded rings, each one in from the last, turning into long pills in narrow tiles.</summary>
    static void Contours(DrawingContext dc, Rect r, double corner, int count, bool picked)
    {
        var area = new Rect(r.X + 10, r.Y + 12, Math.Max(r.Width - 20, 0), Math.Max(r.Height - 20, 0));
        var half = Math.Min(area.Width, area.Height) / 2;
        if (half < 4) return;
        var step = half / (count + 0.6);
        for (var i = 0; i < count; i++)
        {
            var inset = i * step;
            var ring = new Rect(area.X + inset, area.Y + inset, area.Width - inset * 2, area.Height - inset * 2);
            if (ring.Width < 3 || ring.Height < 3) break;
            var radius = Math.Min(corner + inset * 0.9 + 4, Math.Min(ring.Width, ring.Height) / 2);
            var light = 0.32 + 0.55 * (i + 1) / count;
            var brush = new SolidColorBrush(Theme.PhosphorColor) { Opacity = picked ? Math.Min(light + 0.15, 1) : light };
            dc.DrawRoundedRectangle(null, new Pen(brush, 1.1), ring, radius, radius);
        }
    }

    /// <summary>Halftone dots that fade from the top-left corner: a file, one solid thing.</summary>
    static void Halftone(DrawingContext dc, Rect r, bool picked)
    {
        var gap = Math.Max(9, Math.Sqrt(r.Width * r.Height / 2500));
        var far = Math.Sqrt(r.Width * r.Width + r.Height * r.Height);
        var brush = new SolidColorBrush(Theme.PhosphorColor) { Opacity = picked ? 0.85 : 0.6 };
        brush.Freeze();
        for (var y = r.Y + gap; y < r.Bottom; y += gap)
            for (var x = r.X + gap; x < r.Right; x += gap)
            {
                var d = Math.Sqrt((x - r.X) * (x - r.X) + (y - r.Y) * (y - r.Y)) / far;
                var radius = 0.5 + 1.9 * d;
                dc.DrawEllipse(brush, null, new Point(x, y), radius, radius);
            }
    }

    /// <summary>Diagonal hatching: many small things bundled together.</summary>
    static void Hatch(DrawingContext dc, Rect r)
    {
        var pen = Theme.Line(Theme.Faint, 1.2);
        for (var d = -r.Height; d < r.Width; d += 8)
            dc.DrawLine(pen, new Point(r.X + d, r.Bottom), new Point(r.X + d + r.Height, r.Y));
    }

    FormattedText Words(string text, double size, Brush brush, FontFamily family, FontWeight? weight = null, double maxWidth = 0)
    {
        var words = new FormattedText(text, CultureInfo.InvariantCulture, FlowDirection.LeftToRight,
            new Typeface(family, FontStyles.Normal, weight ?? FontWeights.Normal, FontStretches.Normal), size, brush,
            VisualTreeHelper.GetDpi(this).PixelsPerDip) { MaxLineCount = 1, Trimming = TextTrimming.CharacterEllipsis };
        if (maxWidth > 10) words.MaxTextWidth = maxWidth;
        return words;
    }
}

/// <summary>The right-click menu for a tile or a row: Open, Show in Explorer, Move to Recycle Bin.</summary>
static class TileMenu
{
    public static void Show(Model model, Node node, FrameworkElement target)
    {
        var menu = new ContextMenu { PlacementTarget = target, Placement = System.Windows.Controls.Primitives.PlacementMode.MousePoint };
        if (node.IsFolder && node.Children.Count > 0) Add(menu, "Open in the map", () => model.Open(node));
        else Add(menu, "Open", () => { Native.Open(node.Path); model.Flash($"Opening {node.Name}"); });
        Add(menu, "Show in File Explorer", () => { Native.Reveal(node.Path); model.Flash($"Showing {node.Name} in File Explorer"); });
        menu.Items.Add(new Separator());
        var trash = Add(menu, "Move to Recycle Bin\u2026", () => model.TrashNodes(new[] { node }));
        if (model.IsProtected(node)) { trash.IsEnabled = false; trash.Header = "Protected: Windows or your user folder needs it"; }
        menu.IsOpen = true;
    }

    static MenuItem Add(ContextMenu menu, string words, Action action)
    {
        var item = new MenuItem { Header = words };
        item.Click += (_, _) => action();
        menu.Items.Add(item);
        return item;
    }
}
