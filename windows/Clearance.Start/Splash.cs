namespace Clearance.Start;

/// <summary>A small green card that says Clearance is updating, shown while a new version is fetched.</summary>
static class Splash
{
    public static bool While(string words, Func<bool> work)
    {
        var result = false;
        using var form = new Form
        {
            FormBorderStyle = FormBorderStyle.None, StartPosition = FormStartPosition.CenterScreen, Width = 380, Height = 130,
            BackColor = Color.FromArgb(0x0A, 0x1C, 0x13), ShowInTaskbar = true, Text = "Clearance", TopMost = false,
        };
        try { form.Icon = Icon.ExtractAssociatedIcon(Environment.ProcessPath!); } catch (Exception) { }
        var label = new Label
        {
            Text = words, Dock = DockStyle.Fill, TextAlign = ContentAlignment.MiddleCenter,
            ForeColor = Color.FromArgb(0xB8, 0xF3, 0x6B), Font = new Font("Bahnschrift", 15f),
        };
        form.Padding = new Padding(3);
        form.Controls.Add(label);
        form.Paint += (_, e) =>
        {
            using var pen = new Pen(Color.FromArgb(0xB8, 0xF3, 0x6B), 1.5f);
            e.Graphics.DrawRectangle(pen, 1, 1, form.Width - 3, form.Height - 3);
        };
        form.Shown += async (_, _) =>
        {
            result = await Task.Run(work);
            form.Close();
        };
        Application.Run(form);
        return result;
    }
}
