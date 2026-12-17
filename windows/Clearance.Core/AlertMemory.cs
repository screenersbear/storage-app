namespace Clearance.Core;

/// <summary>
/// Remembers which warnings went out, so the same folder or duplicate set
/// doesn't ping again every time the app checks.
/// </summary>
public sealed class AlertMemory
{
    /// <summary>Alert key and when it was last sent.</summary>
    public Dictionary<string, DateTime> Sent { get; set; } = new();
    /// <summary>How long before the same alert may go out again.</summary>
    public TimeSpan QuietPeriod { get; set; } = TimeSpan.FromDays(3);

    /// <summary>True (and remembered) when this alert hasn't gone out recently.</summary>
    public bool ShouldSend(string key, DateTime now)
    {
        if (Sent.TryGetValue(key, out var last) && now - last < QuietPeriod) return false;
        Sent[key] = now;
        Prune(now);
        return true;
    }

    /// <summary>Forgets old entries so the file stays small.</summary>
    public void Prune(DateTime now)
    {
        foreach (var key in Sent.Where(p => now - p.Value >= QuietPeriod * 4).Select(p => p.Key).ToList())
            Sent.Remove(key);
    }

    public static string GrowthKey(GrowthFlag flag) => "growth:" + flag.Path.ToLowerInvariant();
    public static string DuplicateKey(DuplicateSet set) => "dupes:" + set.Key;
    public static string CapacityKey(string drive, CapacityLevel level) => $"space:{drive.ToUpperInvariant()}:{(int)level}";
}
