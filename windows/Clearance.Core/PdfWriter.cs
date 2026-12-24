using System.Globalization;
using System.Text;

namespace Clearance.Core;

/// <summary>An sRGB colour for the PDF.</summary>
public readonly record struct PdfColor(byte R, byte G, byte B)
{
    public static PdfColor Hex(int value) => new((byte)(value >> 16), (byte)(value >> 8), (byte)value);
    internal string Ops => string.Create(CultureInfo.InvariantCulture, $"{R / 255.0:0.###} {G / 255.0:0.###} {B / 255.0:0.###}");
}

/// <summary>
/// One page. Coordinates are points from the top-left corner, like a
/// screen; the writer flips them for PDF, which counts from the bottom.
/// </summary>
public sealed class PdfPage
{
    internal readonly StringBuilder Ops = new();
    public double Width { get; }
    public double Height { get; }

    internal PdfPage(double width, double height) { Width = width; Height = height; }

    static string N(double v) => v.ToString("0.##", CultureInfo.InvariantCulture);
    double Y(double y) => Height - y;

    public void FillRect(double x, double y, double w, double h, PdfColor color) =>
        Ops.Append($"{color.Ops} rg {N(x)} {N(Y(y + h))} {N(w)} {N(h)} re f\n");

    /// <summary>A pill or rounded box, filled or outlined.</summary>
    public void RoundRect(double x, double y, double w, double h, double r, PdfColor color, double stroke = 0)
    {
        r = Math.Min(r, Math.Min(w, h) / 2);
        const double k = 0.5523;
        var (x0, y0, x1, y1) = (x, Y(y + h), x + w, Y(y));
        Ops.Append($"{N(x0 + r)} {N(y0)} m {N(x1 - r)} {N(y0)} l ");
        Ops.Append($"{N(x1 - r + r * k)} {N(y0)} {N(x1)} {N(y0 + r - r * k)} {N(x1)} {N(y0 + r)} c ");
        Ops.Append($"{N(x1)} {N(y1 - r)} l {N(x1)} {N(y1 - r + r * k)} {N(x1 - r + r * k)} {N(y1)} {N(x1 - r)} {N(y1)} c ");
        Ops.Append($"{N(x0 + r)} {N(y1)} l {N(x0 + r - r * k)} {N(y1)} {N(x0)} {N(y1 - r + r * k)} {N(x0)} {N(y1 - r)} c ");
        Ops.Append($"{N(x0)} {N(y0 + r)} l {N(x0)} {N(y0 + r - r * k)} {N(x0 + r - r * k)} {N(y0)} {N(x0 + r)} {N(y0)} c ");
        Ops.Append(stroke > 0 ? $"{color.Ops} RG {N(stroke)} w S\n" : $"{color.Ops} rg f\n");
    }

    public void Line(double x1, double y1, double x2, double y2, double width, PdfColor color, double dash = 0) =>
        Ops.Append($"{color.Ops} RG {N(width)} w {(dash > 0 ? $"[{N(dash)} {N(dash)}] 0 d " : "")}" +
                   $"{N(x1)} {N(Y(y1))} m {N(x2)} {N(Y(y2))} l S [] 0 d\n");

    /// <summary>A circle outline (or ring), dashed if asked.</summary>
    public void Circle(double cx, double cy, double r, double width, PdfColor color, double dash = 0)
    {
        const double k = 0.5523;
        var y = Y(cy);
        Ops.Append($"{color.Ops} RG {N(width)} w {(dash > 0 ? $"[{N(dash)} {N(dash)}] 0 d " : "")}");
        Ops.Append($"{N(cx + r)} {N(y)} m ");
        Ops.Append($"{N(cx + r)} {N(y + r * k)} {N(cx + r * k)} {N(y + r)} {N(cx)} {N(y + r)} c ");
        Ops.Append($"{N(cx - r * k)} {N(y + r)} {N(cx - r)} {N(y + r * k)} {N(cx - r)} {N(y)} c ");
        Ops.Append($"{N(cx - r)} {N(y - r * k)} {N(cx - r * k)} {N(y - r)} {N(cx)} {N(y - r)} c ");
        Ops.Append($"{N(cx + r * k)} {N(y - r)} {N(cx + r)} {N(y - r * k)} {N(cx + r)} {N(y)} c S [] 0 d\n");
    }

    /// <summary>Saves the drawing state and clips to a rectangle until Restore.</summary>
    public void ClipRect(double x, double y, double w, double h) =>
        Ops.Append($"q {N(x)} {N(Y(y + h))} {N(w)} {N(h)} re W n\n");

    public void Restore() => Ops.Append("Q\n");

    /// <summary>Text with its baseline at y.</summary>
    public void Text(double x, double y, string text, PdfFont font, double size, PdfColor color, double tracking = 0)
    {
        var f = (int)font + 1;
        Ops.Append($"BT {color.Ops} rg /F{f} {N(size)} Tf {N(tracking)} Tc {N(x)} {N(Y(y))} Td (");
        foreach (var c in text)
        {
            var b = c > 255 || (c >= 0x80 && c < 0xA0) ? '?' : c;
            if (b is '(' or ')' or '\\') Ops.Append('\\');
            Ops.Append(b);
        }
        Ops.Append(") Tj ET\n");
    }

    /// <summary>Text whose right edge sits at x.</summary>
    public void TextRight(double x, double y, string text, PdfFont font, double size, PdfColor color) =>
        Text(x - PdfFonts.Width(text, font, size), y, text, font, size, color);
}

/// <summary>A small PDF writer: pages of lines, boxes, rings and built-in fonts. No outside library.</summary>
public sealed class PdfDocument
{
    readonly List<PdfPage> pages = new();

    public PdfPage AddPage(double width = 612, double height = 792)
    {
        var page = new PdfPage(width, height);
        pages.Add(page);
        return page;
    }

    public int PageCount => pages.Count;

    public byte[] Save(string title)
    {
        var objects = new List<string>();
        int Add(string body) { objects.Add(body); return objects.Count; }
        var catalog = Add("");          // filled below once the page tree number is known
        var tree = Add("");
        var fonts = Enum.GetValues<PdfFont>().Select(f =>
            Add($"<< /Type /Font /Subtype /Type1 /BaseFont /{PdfFonts.BaseName(f)} /Encoding /WinAnsiEncoding >>")).ToList();
        var fontDict = string.Join(" ", fonts.Select((n, i) => $"/F{i + 1} {n} 0 R"));
        var kids = new List<int>();
        foreach (var page in pages)
        {
            var content = page.Ops.ToString();
            var stream = Add($"<< /Length {Latin1(content).Length} >>\nstream\n{content}endstream");
            kids.Add(Add(string.Create(CultureInfo.InvariantCulture,
                $"<< /Type /Page /Parent {tree} 0 R /MediaBox [0 0 {page.Width:0.##} {page.Height:0.##}] " +
                $"/Resources << /Font << {fontDict} >> >> /Contents {stream} 0 R >>")));
        }
        objects[catalog - 1] = $"<< /Type /Catalog /Pages {tree} 0 R >>";
        objects[tree - 1] = $"<< /Type /Pages /Kids [{string.Join(" ", kids.Select(k => $"{k} 0 R"))}] /Count {kids.Count} >>";
        var info = Add($"<< /Title ({title}) /Creator (Clearance) >>");

        var output = new MemoryStream();
        void Write(string s) { var bytes = Latin1(s); output.Write(bytes, 0, bytes.Length); }
        Write("%PDF-1.4\n");
        var offsets = new List<long>();
        for (var i = 0; i < objects.Count; i++)
        {
            offsets.Add(output.Position);
            Write($"{i + 1} 0 obj\n{objects[i]}\nendobj\n");
        }
        var xref = output.Position;
        Write($"xref\n0 {objects.Count + 1}\n0000000000 65535 f \n");
        foreach (var offset in offsets) Write($"{offset:0000000000} 00000 n \n");
        Write($"trailer\n<< /Size {objects.Count + 1} /Root {catalog} 0 R /Info {info} 0 R >>\nstartxref\n{xref}\n%%EOF\n");
        return output.ToArray();
    }

    static byte[] Latin1(string s) => Encoding.Latin1.GetBytes(s);
}
