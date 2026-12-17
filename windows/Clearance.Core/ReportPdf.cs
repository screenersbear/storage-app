using System.Globalization;

namespace Clearance.Core;

/// <summary>
/// Lays the report out as a light, printable PDF on Letter pages, the same
/// layout as the Mac app's export: a summary on page one, then each section
/// as ranked lines with a share bar, a running header and "Page n of m".
/// </summary>
public static class ReportPdf
{
    const double PageW = 612, PageH = 792, Margin = 44, Top = 40, Bottom = 34, Footer = 30, Summary = 196, Header = 46;
    static double ContentHeight => PageH - Top - Bottom - Footer;
    public static double FirstPageRoom => ContentHeight - Summary;
    public static double OtherPageRoom => ContentHeight - Header;

    // The paper palette: the app's greens, darkened for ink on light paper.
    static readonly PdfColor Sheet = PdfColor.Hex(0xF7FBF0), Ink = PdfColor.Hex(0x10261A), Accent = PdfColor.Hex(0x2E6B34),
        Muted = PdfColor.Hex(0x5B775E), Rule = PdfColor.Hex(0xD3E3C6), Track = PdfColor.Hex(0xE3EED8), Bar = PdfColor.Hex(0x7FB451);

    static readonly CultureInfo Us = CultureInfo.InvariantCulture;
    static string Stamp(DateTime d) => d.ToString("MMM d, yyyy 'at' h:mm tt", Us);
    static double Right => PageW - Margin;

    public static byte[] Make(SpaceReport report)
    {
        var pages = SpaceReport.Paginate(report.PrintItems(), FirstPageRoom, OtherPageRoom);
        var doc = new PdfDocument();
        for (var i = 0; i < pages.Count; i++)
        {
            var page = doc.AddPage(PageW, PageH);
            page.FillRect(0, 0, PageW, PageH, Sheet);
            double y = Top;
            if (i == 0) { DrawSummary(page, report); y += Summary; }
            else { DrawRunningHeader(page, report); y += Header; }
            foreach (var item in pages[i]) { DrawItem(page, item, y); y += item.Height; }
            DrawFooter(page, report, i + 1, pages.Count);
        }
        return doc.Save("Clearance space report");
    }

    /// <summary>The cleared-disc mark in ink: rings with the top-right quarter pulled away.</summary>
    static void Mark(PdfPage page, double cx, double cy, double r, int rings)
    {
        for (var pass = 0; pass < 2; pass++)
        {
            var shift = pass == 0 ? 0 : r * 0.16;
            if (pass == 0) page.ClipRect(cx - r - 2, cy - r - 2, r + 2, 2 * r + 4);
            else page.ClipRect(cx + shift, cy - r - 2 - shift, r + 2, r + 2);
            for (var k = 0; k < rings; k++)
            {
                var rr = r * (1 - (double)k / rings);
                page.Circle(cx - (r - rr) * 0.45 + shift, cy + (r - rr) * 0.45 - shift, rr, r * 0.09, Accent, pass == 1 ? r * 0.12 : 0);
            }
            page.Restore();
            if (pass == 0)
            {
                page.ClipRect(cx, cy, r + 2, r + 2);
                for (var k = 0; k < rings; k++)
                {
                    var rr = r * (1 - (double)k / rings);
                    page.Circle(cx - (r - rr) * 0.45, cy + (r - rr) * 0.45, rr, r * 0.09, Accent);
                }
                page.Restore();
            }
        }
    }

    static void DrawSummary(PdfPage page, SpaceReport report)
    {
        var y = Top;
        Mark(page, Margin + 13, y + 13, 12, 4);
        page.Text(Margin + 34, y + 17, "CLEARANCE", PdfFont.SansBold, 11, Accent, 3);
        var stamp = "SPACE REPORT  ·  " + Stamp(report.MadeAt).ToUpperInvariant();
        page.Text(Right - PdfFonts.Width(stamp, PdfFont.MonoBold, 7.5) - stamp.Length * 1.5, y + 16, stamp, PdfFont.MonoBold, 7.5, Muted, 1.5);
        page.Text(Margin, y + 70, SizeFormat.Text(report.ScannedTotal) + " used", PdfFont.SansBold, 30, Ink);
        var parts = new List<string> { report.ScanRoot, SizeFormat.Items(report.ItemCount) };
        if (report.ScannedAt is { } at) parts.Add("scanned " + Stamp(at));
        if (report.Unreadable > 0) parts.Add($"{report.Unreadable} folders couldn't be read");
        page.Text(Margin, y + 86, PdfFonts.FitMiddle(string.Join("  ·  ", parts), PdfFont.Mono, 8, Right - Margin), PdfFont.Mono, 8, Muted);

        var column = (Right - Margin) / 3;
        void Readout(int index, string title, string value, string note)
        {
            var x = Margin + index * column;
            page.Text(x, y + 112, title.ToUpperInvariant(), PdfFont.MonoBold, 7, Accent, 1.6);
            page.Text(x, y + 131, value, PdfFont.SansBold, 15, Ink);
            page.Text(x, y + 143, note, PdfFont.Mono, 7.5, Muted);
        }
        var cap = report.Capacity;
        Readout(0, "Free space", cap != null ? SizeFormat.Text(cap.Free) : "Unknown", cap != null ? $"of {SizeFormat.Text(cap.Total)} on this drive" : "");
        var dupes = report.Duplicates.Count;
        Readout(1, "Extra copies", dupes == 0 ? "None found" : SizeFormat.Text(report.DuplicateWaste),
                dupes == 0 ? "none found yet" : dupes == 1 ? "in 1 duplicate set" : $"in {dupes} duplicate sets");
        Readout(2, "Growing fast", report.Growth.Count.ToString(Us), report.Growth.Count == 1 ? "folder this week" : "folders this week");
        if (cap != null)
        {
            var w = Right - Margin;
            page.RoundRect(Margin, y + 156, w, 7, 3.5, Track);
            page.RoundRect(Margin, y + 156, Math.Max(w * Math.Min(cap.UsedFraction, 1), 3), 7, 3.5, Bar);
            page.RoundRect(Margin, y + 156, w, 7, 3.5, Accent, 0.6);
            page.Text(Margin, y + 174, $"The whole drive: {SizeFormat.Text(cap.Used)} used of {SizeFormat.Text(cap.Total)} ({Math.Round(cap.UsedFraction * 100)}%)", PdfFont.Mono, 7, Muted);
        }
    }

    static void DrawRunningHeader(PdfPage page, SpaceReport report)
    {
        Mark(page, Margin + 8, Top + 8, 7.5, 3);
        page.Text(Margin + 24, Top + 11, "CLEARANCE SPACE REPORT", PdfFont.MonoBold, 8, Accent, 2);
        var root = PdfFonts.FitMiddle(report.ScanRoot, PdfFont.Mono, 8, 240);
        page.TextRight(Right, Top + 11, root, PdfFont.Mono, 8, Muted);
        page.FillRect(Margin, Top + 22, Right - Margin, 1, Rule);
    }

    static void DrawFooter(PdfPage page, SpaceReport report, int number, int count)
    {
        var y = PageH - Bottom;
        page.FillRect(Margin, y - 16, Right - Margin, 1, Rule);
        page.Text(Margin, y - 4, "Made by Clearance, " + Stamp(report.MadeAt), PdfFont.Mono, 7.5, Muted);
        page.TextRight(Right, y - 4, $"Page {number} of {count}", PdfFont.Mono, 7.5, Muted);
    }

    static void DrawItem(PdfPage page, PrintItem item, double y)
    {
        switch (item)
        {
            case PrintItem.Section s:
                page.Text(Margin, y + 31, s.Title.ToUpperInvariant(), PdfFont.MonoBold, 8.5, Accent, 2);
                var noteX = Margin + PdfFonts.Width(s.Title, PdfFont.MonoBold, 8.5) + s.Title.Length * 2 + 10;
                page.Text(noteX, y + 31, PdfFonts.FitEnd(s.Note, PdfFont.Sans, 8, Right - noteX), PdfFont.Sans, 8, Muted);
                page.FillRect(Margin, y + 36, Right - Margin, 1.2, Accent);
                break;
            case PrintItem.Line l:
                Row(page, y, l.Rank.ToString("00", Us), l.Entry.Name, l.Entry.Path, SizeFormat.Text(l.Entry.Bytes), l.Entry.Share);
                break;
            case PrintItem.Grow g:
                Row(page, y, "+", PathText.Name(g.Flag.Path),
                    $"{g.Flag.Path}  ·  since {g.Flag.Since.ToString("MMM d", Us)}, now {SizeFormat.Text(g.Flag.NewSize)}",
                    SizeFormat.Growth(g.Flag.Growth), null);
                break;
            case PrintItem.Duplicate d:
                var set = d.Set;
                page.Text(Margin, y + 13, "x" + set.Paths.Count, PdfFont.MonoBold, 7.5, Muted);
                var title = $"{PathText.Name(set.Paths.FirstOrDefault() ?? "")}  ·  {SizeFormat.Text(set.AllocatedEach)} each";
                page.Text(Margin + 26, y + 13, PdfFonts.FitEnd(title, PdfFont.SansBold, 9.5, Right - Margin - 110), PdfFont.SansBold, 9.5, Ink);
                for (var i = 0; i < Math.Min(set.Paths.Count, 4); i++)
                {
                    var text = i == 3 && set.Paths.Count > 4 ? $"and {set.Paths.Count - 3} more copies" : set.Paths[i];
                    page.Text(Margin + 26, y + 22 + 9 * i, PdfFonts.FitMiddle(text, PdfFont.Mono, 6.5, Right - Margin - 110), PdfFont.Mono, 6.5, Muted);
                }
                page.TextRight(Right, y + 13, "+" + SizeFormat.Text(set.Wasted), PdfFont.MonoBold, 9, Ink);
                page.FillRect(Margin, y + item.Height - 0.6, Right - Margin, 0.6, Rule);
                break;
            case PrintItem.Nothing n:
                page.Text(Margin, y + 15, n.Text, PdfFont.Sans, 8.5, Muted);
                break;
        }
    }

    static void Row(PdfPage page, double y, string rank, string name, string path, string value, double? share)
    {
        page.Text(Margin, y + 13, rank, PdfFont.MonoBold, 7.5, Muted);
        var textWidth = Right - Margin - 26 - 140;
        page.Text(Margin + 26, y + 11, PdfFonts.FitEnd(name, PdfFont.SansBold, 9.5, textWidth), PdfFont.SansBold, 9.5, Ink);
        page.Text(Margin + 26, y + 20.5, PdfFonts.FitMiddle(path, PdfFont.Mono, 6.5, textWidth), PdfFont.Mono, 6.5, Muted);
        if (share is { } s)
        {
            var barX = Right - 130;
            page.RoundRect(barX, y + 10, 54, 4, 2, Track);
            page.RoundRect(barX, y + 10, Math.Max(54 * Math.Min(s, 1), 1.5), 4, 2, Bar);
            page.TextRight(Right, y + 20.5, SizeFormat.Percent(s), PdfFont.Mono, 6.5, Muted);
        }
        page.TextRight(Right, y + 11, value, PdfFont.MonoBold, 9, Ink);
        page.FillRect(Margin, y + 26.4, Right - Margin, 0.6, Rule);
    }
}
