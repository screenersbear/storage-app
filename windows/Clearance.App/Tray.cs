using System.Windows;
using Forms = System.Windows.Forms;
using Drawing = System.Drawing;

namespace Clearance.App;

/// <summary>
/// The tray icon, Windows' version of the Mac menu-bar helper: free space at
/// a glance, Open, Scan again, notifications on or off, Open at sign-in, and
/// Quit. Clearance's notifications come from here too.
/// </summary>
sealed class Tray : IDisposable
{
    const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";
    readonly Model model;
    readonly MainWindow window;
    readonly Forms.NotifyIcon icon = new();
    readonly Forms.ToolStripMenuItem freeLine, notifications, atSignIn;

    public Tray(Model model, MainWindow window)
    {
        this.model = model; this.window = window;
        try
        {
            var stream = Application.GetResourceStream(new Uri("pack://application:,,,/Assets/clearance.ico")).Stream;
            icon.Icon = new Drawing.Icon(stream, Forms.SystemInformation.SmallIconSize);
        }
        catch (Exception) { icon.Icon = Drawing.SystemIcons.Application; }
        var menu = new Forms.ContextMenuStrip { Renderer = new Forms.ToolStripProfessionalRenderer(new GreenColors()), ShowImageMargin = false, ShowCheckMargin = true };
        menu.Font = new Drawing.Font("Segoe UI", 9.5f);
        freeLine = new Forms.ToolStripMenuItem("") { Enabled = false };
        notifications = new Forms.ToolStripMenuItem("Notifications", null, (_, _) => ToggleNotifications()) { CheckOnClick = false };
        atSignIn = new Forms.ToolStripMenuItem("Open at sign-in", null, (_, _) => ToggleSignIn());
        menu.Items.AddRange(new Forms.ToolStripItem[]
        {
            freeLine,
            new Forms.ToolStripMenuItem("Open Clearance", null, (_, _) => window.Bring()),
            new Forms.ToolStripMenuItem("Scan again", null, (_, _) => { model.Scan(); }),
            new Forms.ToolStripSeparator(),
            notifications, atSignIn,
            new Forms.ToolStripSeparator(),
            new Forms.ToolStripMenuItem("Quit Clearance", null, (_, _) => Quit()),
        });
        foreach (Forms.ToolStripItem item in menu.Items) item.ForeColor = Drawing.Color.FromArgb(0xDD, 0xFF, 0xC2);
        freeLine.ForeColor = Drawing.Color.FromArgb(0xB8, 0xF3, 0x6B);
        menu.Opening += (_, _) => Refresh();
        icon.ContextMenuStrip = menu;
        icon.DoubleClick += (_, _) => window.Bring();
        icon.MouseClick += (_, e) => { if (e.Button == Forms.MouseButtons.Left) window.Bring(); };
        icon.BalloonTipClicked += (_, _) => window.Bring();
        model.Alert += (title, words) => icon.ShowBalloonTip(10_000, title, words, Forms.ToolTipIcon.None);
        model.Changed += Refresh;
        window.HiddenToTray += () =>
        {
            if (model.Settings.ToldAboutTray) return;
            model.Settings.ToldAboutTray = true; model.SaveSettings();
            icon.ShowBalloonTip(6000, "Clearance is still here", "It keeps an eye on free space from the tray. Right-click the icon to quit.", Forms.ToolTipIcon.None);
        };
        Refresh();
        icon.Visible = true;
    }

    void Refresh()
    {
        var drive = model.Drive;
        var text = drive == null ? "Clearance" : $"{SizeFormat.Text(drive.Free)} free on {drive.Letter}";
        freeLine.Text = text;
        icon.Text = ("Clearance \u00b7 " + text).Length > 63 ? "Clearance" : "Clearance \u00b7 " + text;
        notifications.Checked = model.Settings.NotificationsOn;
        atSignIn.Checked = SignInCommand() != null;
    }

    void ToggleNotifications()
    {
        model.Settings.NotificationsOn = !model.Settings.NotificationsOn;
        model.SaveSettings();
        model.Flash(model.Settings.NotificationsOn ? "Notifications on" : "Notifications off");
        Refresh();
    }

    static string? SignInCommand()
    {
        using var key = Microsoft.Win32.Registry.CurrentUser.OpenSubKey(RunKey);
        return key?.GetValue("Clearance") as string;
    }

    /// <summary>Starts Clearance in the tray when you sign in to Windows (off until you turn it on).</summary>
    void ToggleSignIn()
    {
        using var key = Microsoft.Win32.Registry.CurrentUser.CreateSubKey(RunKey);
        if (SignInCommand() != null) { key.DeleteValue("Clearance", false); model.Flash("Clearance won't open at sign-in"); }
        else
        {
            var target = File.Exists(Places.Launcher) ? Places.Launcher : Environment.ProcessPath ?? "";
            key.SetValue("Clearance", $"\"{target}\" --background");
            model.Flash("Clearance will open in the tray when you sign in");
        }
        Refresh();
    }

    public void Quit()
    {
        window.Quitting = true;
        icon.Visible = false;
        model.StopScan();
        Application.Current.Shutdown();
    }

    public void Dispose()
    {
        icon.Visible = false;
        icon.Dispose();
    }

    /// <summary>The tray menu's colours: the app's deep green with a phosphor highlight.</summary>
    sealed class GreenColors : Forms.ProfessionalColorTable
    {
        static readonly Drawing.Color Ground = Drawing.Color.FromArgb(0x0A, 0x1C, 0x13);
        static readonly Drawing.Color Lit = Drawing.Color.FromArgb(0x16, 0x36, 0x1F);
        static readonly Drawing.Color Edge = Drawing.Color.FromArgb(0x3F, 0x7A, 0x47);
        public override Drawing.Color ToolStripDropDownBackground => Ground;
        public override Drawing.Color MenuBorder => Edge;
        public override Drawing.Color MenuItemBorder => Edge;
        public override Drawing.Color MenuItemSelected => Lit;
        public override Drawing.Color MenuItemSelectedGradientBegin => Lit;
        public override Drawing.Color MenuItemSelectedGradientEnd => Lit;
        public override Drawing.Color ImageMarginGradientBegin => Ground;
        public override Drawing.Color ImageMarginGradientMiddle => Ground;
        public override Drawing.Color ImageMarginGradientEnd => Ground;
        public override Drawing.Color SeparatorDark => Edge;
        public override Drawing.Color SeparatorLight => Ground;
        public override Drawing.Color CheckBackground => Lit;
        public override Drawing.Color CheckSelectedBackground => Lit;
        public override Drawing.Color CheckPressedBackground => Lit;
    }
}
