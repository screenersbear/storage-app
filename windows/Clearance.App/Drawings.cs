using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Effects;

namespace Clearance.App;

/// <summary>
/// Clearance's mark: a disc's grooves as eccentric rings leaning to the lower
/// left, with the top-right quarter cleared out and pulled away as a dashed
/// ghost. It reads as a disk, and as the space you get back.
/// </summary>
sealed class ClearMark : FrameworkElement
{
    readonly int rings;

    public ClearMark(int rings = 5, double size = 34)
    {
        this.rings = rings;
        Width = Height = size;
        Effect = new DropShadowEffect { Color = Theme.PhosphorColor, BlurRadius = 8, ShadowDepth = 0, Opacity = 0.7 };
    }

    protected override void OnRender(DrawingContext dc)
    {
        var side = Math.Min(ActualWidth, ActualHeight);
        var r = side / 2.36;
        var c = new Point(ActualWidth / 2 - r * 0.08, ActualHeight / 2 + r * 0.08);
        var line = Math.Max(side * 0.045, 1);
        var pen = Theme.Line(Theme.Phosphor, line);
        var dashed = new Pen(Theme.Phosphor, line) { DashStyle = new DashStyle(new[] { 2.0, 1.8 }, 0) };

        // Three quarters: everything but the top-right quadrant.
        var keep = new PathGeometry(new[] { new PathFigure(new Point(c.X - r - 4, c.Y - r - 4), new PathSegment[]
        {
            new LineSegment(new Point(c.X, c.Y - r - 4), false), new LineSegment(c, false),
            new LineSegment(new Point(c.X + r + 4, c.Y), false), new LineSegment(new Point(c.X + r + 4, c.Y + r + 4), false),
            new LineSegment(new Point(c.X - r - 4, c.Y + r + 4), false),
        }, true) });
        dc.PushClip(keep);
        DrawGrooves(dc, c, r, pen);
        dc.Pop();

        // The cleared quarter, pulled up and right.
        var shift = r * 0.16;
        dc.PushTransform(new TranslateTransform(shift, -shift));
        dc.PushClip(new RectangleGeometry(new Rect(c.X, c.Y - r - 4, r + 4, r + 4)));
        dc.PushOpacity(0.8);
        DrawGrooves(dc, c, r, dashed);
        dc.Pop(); dc.Pop(); dc.Pop();

        // The edges of the cut.
        var cut = Theme.Line(Theme.Phosphor, line);
        dc.DrawLine(cut, new Point(c.X, c.Y - r), c);
        dc.DrawLine(cut, c, new Point(c.X + r, c.Y));
    }

    void DrawGrooves(DrawingContext dc, Point c, double r, Pen pen)
    {
        for (var i = 0; i < rings; i++)
        {
            var rr = r * (1 - (double)i / rings);
            var o = new Point(c.X - (r - rr) * 0.45, c.Y + (r - rr) * 0.45);
            dc.DrawEllipse(null, pen, o, rr, rr);
        }
    }
}

/// <summary>
/// Used space as an arc, with quiet rings inside it and a dot in the middle,
/// like the round badge on a HUD. It sweeps to its figure when it changes.
/// </summary>
sealed class RingGauge : FrameworkElement
{
    double shown, target;
    DateTime sweepStart;
    double sweepFrom;

    public RingGauge(double size = 58)
    {
        Width = Height = size;
        Effect = new DropShadowEffect { Color = Theme.PhosphorColor, BlurRadius = 9, ShadowDepth = 0, Opacity = 0.55 };
    }

    public void Show(double usedFraction)
    {
        target = Math.Clamp(usedFraction, 0, 1);
        if (!Theme.MotionOn) { shown = target; InvalidateVisual(); return; }
        sweepFrom = shown;
        sweepStart = DateTime.Now;
        CompositionTarget.Rendering -= Step;
        CompositionTarget.Rendering += Step;
    }

    void Step(object? sender, EventArgs e)
    {
        var t = Math.Min((DateTime.Now - sweepStart).TotalSeconds / 1.2, 1);
        var eased = 1 - Math.Pow(1 - t, 3);
        shown = sweepFrom + (target - sweepFrom) * eased;
        InvalidateVisual();
        if (t >= 1) CompositionTarget.Rendering -= Step;
    }

    protected override void OnRender(DrawingContext dc)
    {
        var c = new Point(ActualWidth / 2, ActualHeight / 2);
        var r = Math.Min(ActualWidth, ActualHeight) / 2 - 4;
        dc.DrawEllipse(null, Theme.Line(Theme.Faint, 4), c, r, r);
        var fraction = Math.Max(shown, 0.01);
        if (fraction >= 0.999) dc.DrawEllipse(null, Theme.Line(Theme.Phosphor, 4), c, r, r);
        else
        {
            var angle = fraction * 2 * Math.PI;
            var start = new Point(c.X, c.Y - r);
            var end = new Point(c.X + r * Math.Sin(angle), c.Y - r * Math.Cos(angle));
            var arc = new PathGeometry(new[] { new PathFigure(start, new[] { new ArcSegment(end, new Size(r, r), 0, fraction > 0.5, SweepDirection.Clockwise, true) }, false) });
            dc.DrawGeometry(null, Theme.Line(Theme.Phosphor, 4), arc);
        }
        dc.DrawEllipse(null, Theme.Line(Theme.Dim, 1), c, r - 10, r - 10);
        dc.DrawEllipse(null, Theme.Line(Theme.Faint, 1), c, r - 16, r - 16);
        dc.DrawEllipse(Theme.Phosphor, null, c, 2.5, 2.5);
    }
}
