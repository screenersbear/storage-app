namespace Clearance.Core;

/// <summary>How full a drive is, and whether that needs a warning.</summary>
public sealed record CapacityStatus(long Total, long Free, CapacityLevel Level)
{
    public long Used => Math.Max(Total - Free, 0);
    public double UsedFraction => Total > 0 ? (double)Used / Total : 0;

    /// <summary>Low: under 15% or 30 GB free. Critical: under 5% or 10 GB free.</summary>
    public static CapacityStatus Evaluate(long total, long free,
        double lowFraction = 0.15, long lowBytes = 30_000_000_000,
        double criticalFraction = 0.05, long criticalBytes = 10_000_000_000)
    {
        var fraction = total > 0 ? (double)free / total : 1;
        var level = fraction < criticalFraction || free < criticalBytes ? CapacityLevel.Critical
                  : fraction < lowFraction || free < lowBytes ? CapacityLevel.Low
                  : CapacityLevel.Fine;
        return new CapacityStatus(total, free, level);
    }

    /// <summary>Short words, like "84 GB free of 1 TB".</summary>
    public string Summary => $"{SizeFormat.Text(Free)} free of {SizeFormat.Text(Total)}";
}

public enum CapacityLevel { Fine = 0, Low = 1, Critical = 2 }
