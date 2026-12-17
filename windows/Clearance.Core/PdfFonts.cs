namespace Clearance.Core;

/// <summary>The four built-in PDF fonts the report uses. Every PDF reader has them, so nothing is embedded.</summary>
public enum PdfFont { Sans, SansBold, Mono, MonoBold }

/// <summary>Character widths for the built-in fonts, so text can be measured and cut to fit.</summary>
public static class PdfFonts
{
    // Adobe's published widths (per 1000 units) for characters 32 to 126.
    static readonly int[] Helvetica =
    {
        278, 278, 355, 556, 556, 889, 667, 191, 333, 333, 389, 584, 278, 333, 278, 278,
        556, 556, 556, 556, 556, 556, 556, 556, 556, 556, 278, 278, 584, 584, 584, 556,
        1015, 667, 667, 722, 722, 667, 611, 778, 722, 278, 500, 667, 556, 833, 722, 778,
        667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 278, 278, 278, 469, 556,
        333, 556, 556, 500, 556, 556, 278, 556, 556, 222, 222, 500, 222, 833, 556, 556,
        556, 556, 333, 500, 278, 556, 500, 722, 500, 500, 500, 334, 260, 334, 584,
    };

    static readonly int[] HelveticaBold =
    {
        278, 333, 474, 556, 556, 889, 722, 238, 333, 333, 389, 584, 278, 333, 278, 278,
        556, 556, 556, 556, 556, 556, 556, 556, 556, 556, 333, 333, 584, 584, 584, 611,
        975, 722, 722, 722, 722, 667, 611, 778, 722, 278, 556, 722, 611, 833, 722, 778,
        667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 333, 278, 333, 584, 556,
        333, 556, 611, 556, 611, 556, 333, 611, 611, 278, 278, 556, 278, 889, 611, 611,
        611, 611, 389, 556, 333, 611, 556, 778, 556, 556, 500, 389, 280, 389, 584,
    };

    public static string BaseName(PdfFont font) => font switch
    {
        PdfFont.Sans => "Helvetica",
        PdfFont.SansBold => "Helvetica-Bold",
        PdfFont.Mono => "Courier",
        _ => "Courier-Bold",
    };

    /// <summary>Width of text in points.</summary>
    public static double Width(string text, PdfFont font, double size)
    {
        if (font is PdfFont.Mono or PdfFont.MonoBold) return text.Length * 0.6 * size;
        var table = font == PdfFont.SansBold ? HelveticaBold : Helvetica;
        double units = 0;
        foreach (var c in text) units += c >= 32 && c <= 126 ? table[c - 32] : 556;
        return units * size / 1000;
    }

    /// <summary>Cuts text in the middle with "..." so it fits (paths keep both ends).</summary>
    public static string FitMiddle(string text, PdfFont font, double size, double width)
    {
        if (Width(text, font, size) <= width) return text;
        var keep = text.Length;
        while (keep > 4)
        {
            keep--;
            var head = text[..((keep + 1) / 2)];
            var tail = text[^(keep / 2)..];
            var candidate = head + "..." + tail;
            if (Width(candidate, font, size) <= width) return candidate;
        }
        return "...";
    }

    /// <summary>Cuts text at the end with "..." so it fits.</summary>
    public static string FitEnd(string text, PdfFont font, double size, double width)
    {
        if (Width(text, font, size) <= width) return text;
        for (var keep = text.Length - 1; keep > 0; keep--)
        {
            var candidate = text[..keep].TrimEnd() + "...";
            if (Width(candidate, font, size) <= width) return candidate;
        }
        return "...";
    }
}
