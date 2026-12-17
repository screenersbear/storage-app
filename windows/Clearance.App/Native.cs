using System.Diagnostics;
using System.Runtime.InteropServices;

namespace Clearance.App;

/// <summary>The few Windows calls WPF doesn't wrap: the Recycle Bin, cluster size and the dark title bar.</summary>
static class Native
{
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct ShFileOp
    {
        public IntPtr Owner;
        public uint Func;
        public string From;
        public string? To;
        public ushort Flags;
        [MarshalAs(UnmanagedType.Bool)] public bool AnyAborted;
        public IntPtr NameMappings;
        public string? ProgressTitle;
    }

    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    static extern int SHFileOperation(ref ShFileOp op);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool GetDiskFreeSpace(string root, out uint sectorsPerCluster, out uint bytesPerSector,
                                        out uint freeClusters, out uint totalClusters);

    [DllImport("dwmapi.dll")]
    static extern int DwmSetWindowAttribute(IntPtr hwnd, int attribute, ref int value, int size);

    const uint Delete = 3;
    const ushort AllowUndo = 0x40, NoConfirmation = 0x10, NoErrorUi = 0x400, WantNukeWarning = 0x4000, Silent = 0x4;

    /// <summary>
    /// Moves items to the Recycle Bin, never deleting them for good. If Windows
    /// would have to destroy something (too big for the bin, or no bin on that
    /// drive) it asks first, and saying no keeps the item. Returns false if
    /// anything was stopped.
    /// </summary>
    public static bool Recycle(IntPtr owner, IEnumerable<string> paths)
    {
        var list = string.Join('\0', paths) + "\0\0";
        var op = new ShFileOp
        {
            Owner = owner, Func = Delete, From = list,
            Flags = (ushort)(AllowUndo | NoConfirmation | WantNukeWarning | NoErrorUi | Silent),
        };
        var code = SHFileOperation(ref op);
        return code == 0 && !op.AnyAborted;
    }

    /// <summary>The drive's cluster size, used to work out size on disk. 4096 when Windows won't say.</summary>
    public static long ClusterSize(string root)
    {
        try
        {
            if (GetDiskFreeSpace(root, out var sectors, out var bytes, out _, out _) && sectors > 0 && bytes > 0)
                return (long)sectors * bytes;
        }
        catch (Exception) { }
        return 4096;
    }

    /// <summary>A dark title bar tinted the app's ground green (Windows 11; Windows 10 just goes dark).</summary>
    public static void DarkTitleBar(IntPtr hwnd)
    {
        try
        {
            var on = 1;
            DwmSetWindowAttribute(hwnd, 20, ref on, sizeof(int));
            var caption = 0x0C1206;   // COLORREF is 0x00BBGGRR: the ground colour 06120C
            DwmSetWindowAttribute(hwnd, 35, ref caption, sizeof(int));
            var text = 0xC2FFDD;
            DwmSetWindowAttribute(hwnd, 36, ref text, sizeof(int));
        }
        catch (Exception) { }
    }

    /// <summary>Shows the item picked in File Explorer.</summary>
    public static void Reveal(string path)
    {
        try
        {
            if (Directory.Exists(path) && PathText.IsRoot(path))
                Process.Start(new ProcessStartInfo("explorer.exe", $"\"{path}\"") { UseShellExecute = true });
            else
                Process.Start(new ProcessStartInfo("explorer.exe", $"/select,\"{path}\"") { UseShellExecute = true });
        }
        catch (Exception) { }
    }

    /// <summary>Opens a file or folder the way double-clicking it in Explorer would.</summary>
    public static void Open(string path)
    {
        try { Process.Start(new ProcessStartInfo(path) { UseShellExecute = true }); }
        catch (Exception) { }
    }
}
