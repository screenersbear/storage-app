namespace Clearance.App;

/// <summary>One drive Clearance can scan: a local disk, a USB drive or a mapped network drive like Z:.</summary>
sealed record DriveSpot(string Root, string Label, bool IsNetwork, long Total, long Free)
{
    public CapacityStatus Status => CapacityStatus.Evaluate(Total, Free);
    /// <summary>"C:" from "C:\".</summary>
    public string Letter => Root.TrimEnd('\\');
    public string Title => string.IsNullOrWhiteSpace(Label) ? Letter : $"{Letter}  {Label}";
}

static class Drives
{
    /// <summary>The drives that are ready now. Optical drives and empty card readers are left out.</summary>
    public static List<DriveSpot> List()
    {
        var found = new List<DriveSpot>();
        foreach (var drive in DriveInfo.GetDrives())
        {
            try
            {
                if (!drive.IsReady) continue;
                if (drive.DriveType is not (DriveType.Fixed or DriveType.Network or DriveType.Removable)) continue;
                found.Add(new DriveSpot(drive.RootDirectory.FullName, drive.VolumeLabel,
                    drive.DriveType == DriveType.Network, drive.TotalSize, drive.AvailableFreeSpace));
            }
            catch (Exception) { }   // a network drive that has gone away
        }
        return found;
    }

    /// <summary>The drive a folder sits on, read fresh.</summary>
    public static DriveSpot? For(string path)
    {
        var root = Path.GetPathRoot(path);
        if (string.IsNullOrEmpty(root)) return null;
        try
        {
            var drive = new DriveInfo(root);
            if (!drive.IsReady) return null;
            return new DriveSpot(drive.RootDirectory.FullName, drive.VolumeLabel, drive.DriveType == DriveType.Network,
                                 drive.TotalSize, drive.AvailableFreeSpace);
        }
        catch (Exception) { return null; }
    }

    /// <summary>
    /// True for network drives and UNC paths: those have no Recycle Bin, so
    /// Clearance never moves anything there (it would be gone for good).
    /// </summary>
    public static bool IsNetwork(string path)
    {
        if (path.StartsWith(@"\\", StringComparison.Ordinal)) return true;
        var root = Path.GetPathRoot(path);
        if (string.IsNullOrEmpty(root)) return false;
        try { return new DriveInfo(root).DriveType == DriveType.Network; }
        catch (Exception) { return false; }
    }
}
