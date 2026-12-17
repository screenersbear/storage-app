using System.Windows;
using System.Windows.Media;

namespace Clearance.App;

/// <summary>
/// A wire floor grid that bends up into a wave on the right, drawn faintly
/// behind the header. It drifts slowly while the window is in front, and
/// holds still when Windows' animation effects are off.
/// </summary>
sealed class WaveView : FrameworkElement
{
    readonly DateTime started = DateTime.Now;
    DateTime lastFrame;
    bool running;

    public WaveView()
    {
        IsHitTestVisible = false;
        Loaded += (_, _) => Run(Theme.MotionOn);
        Unloaded += (_, _) => Run(false);
    }

    /// <summary>Starts or stops the drift (the window calls this as it comes and goes).</summary>
    public void Run(bool on)
    {
        on &= Theme.MotionOn;
        if (on == running) return;
        running = on;
        if (on) CompositionTarget.Rendering += Frame; else CompositionTarget.Rendering -= Frame;
        InvalidateVisual();
    }

    void Frame(object? sender, EventArgs e)
    {
        // About 20 frames a second is plenty for a slow swell and keeps the CPU quiet.
        if ((DateTime.Now - lastFrame).TotalMilliseconds < 50) return;
        lastFrame = DateTime.Now;
        InvalidateVisual();
    }

    protected override void OnRender(DrawingContext dc)
    {
        var time = running ? (DateTime.Now - started).TotalSeconds : 0;
        dc.DrawGeometry(null, Theme.Line(Theme.Faint, 1), Grid(new Rect(0, 0, ActualWidth, ActualHeight), 26, 9, 0.55, time));
    }

    /// <summary>The grid's lines. Three slow motions (14 s, 9 s, about 10 s) so the swell never visibly repeats.</summary>
    public static StreamGeometry Grid(Rect rect, int columns, int rows, double lift, double time)
    {
        var sway = 0.035 * Math.Sin(time * Math.PI * 2 / 14);
        var breathe = 1 + 0.12 * Math.Sin(time * Math.PI * 2 / 9);
        var ripplePhase = time * 0.6;
        var rippleSize = time == 0 ? 0 : 0.03;
        Point P(double u, double v)
        {
            var perspective = 0.35 + 0.65 * v;
            var x = rect.Left + rect.Width / 2 + (u - 0.5) * rect.Width * perspective * 1.15;
            var y = rect.Top + rect.Height * (0.25 + 0.75 * Math.Pow(v, 1.6));
            var crest = (u - 0.78 - sway) / 0.16;
            y -= Math.Exp(-crest * crest) * (0.6 + 0.4 * v) * rect.Height * lift * breathe;
            y += Math.Sin(u * Math.PI * 2.4 + v * 2 - ripplePhase) * rect.Height * rippleSize * (0.3 + 0.7 * v);
            return new Point(x, y);
        }
        var geometry = new StreamGeometry();
        using (var ctx = geometry.Open())
        {
            for (var i = 0; i <= columns; i++)
            {
                var u = (double)i / columns;
                ctx.BeginFigure(P(u, 0), false, false);
                for (var j = 1; j <= 40; j++) ctx.LineTo(P(u, j / 40.0), true, false);
            }
            for (var j = 0; j <= rows; j++)
            {
                var v = (double)j / rows;
                ctx.BeginFigure(P(0, v), false, false);
                for (var i = 1; i <= 80; i++) ctx.LineTo(P(i / 80.0, v), true, false);
            }
        }
        geometry.Freeze();
        return geometry;
    }
}
