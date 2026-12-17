using System.Globalization;

namespace Clearance.Core;

/// <summary>Turns byte counts into short labels (1 KB = 1000 bytes, like the Mac app).</summary>
public static class SizeFormat
{
    static readonly string[] Units = { "bytes", "KB", "MB", "GB", "TB", "PB" };
    static readonly CultureInfo Us = CultureInfo.InvariantCulture;

    /// <summary>"1.2 GB", "980 MB", "12 bytes".</summary>
    public static string Text(long bytes)
    {
        if (bytes < 1000) return bytes == 1 ? "1 byte" : $"{Math.Max(bytes, 0)} bytes";
        double value = bytes;
        var unit = 0;
        while (value >= 1000 && unit < Units.Length - 1) { value /= 1000; unit++; }
        string text;
        if (unit == 1 || value >= 100) text = Math.Round(value, MidpointRounding.AwayFromZero).ToString("0", Us);
        else if (value >= 10) text = value.ToString("0.0", Us);
        else text = value.ToString("0.00", Us);
        return $"{TrimZeros(text)} {Units[unit]}";
    }

    /// <summary>"12,345 items" or "1 item".</summary>
    public static string Items(long count) =>
        count == 1 ? "1 item" : count.ToString("#,0", Us) + " items";

    /// <summary>A growth amount with a sign, like "+4.2 GB".</summary>
    public static string Growth(long bytes) => bytes >= 0 ? "+" + Text(bytes) : "-" + Text(-bytes);

    /// <summary>A share as "38.2%".</summary>
    public static string Percent(double share) => (share * 100).ToString("0.0", Us) + "%";

    static string TrimZeros(string text)
    {
        if (!text.Contains('.')) return text;
        return text.TrimEnd('0').TrimEnd('.');
    }
}
