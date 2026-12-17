using System.Text.Json;

namespace Clearance.Core;

/// <summary>
/// Small JSON files the app keeps between runs (history, alerts, duplicates,
/// settings), in %LOCALAPPDATA%\Clearance. A file that can't be read is
/// treated as empty rather than stopping the app.
/// </summary>
public sealed class Store
{
    static readonly JsonSerializerOptions Options = new() { WriteIndented = false };

    public Store(string folder) { Folder = folder; }

    public string Folder { get; }

    public static Store Default() =>
        new(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Clearance", "data"));

    public string PathFor(string name) => Path.Combine(Folder, name);

    public T Load<T>(string name) where T : new()
    {
        try
        {
            var path = PathFor(name);
            if (!File.Exists(path)) return new T();
            return JsonSerializer.Deserialize<T>(File.ReadAllText(path), Options) ?? new T();
        }
        catch (Exception e) when (e is IOException or JsonException or UnauthorizedAccessException or NotSupportedException)
        {
            return new T();
        }
    }

    /// <summary>Writes through a temporary file so a crash never leaves half a file.</summary>
    public void Save<T>(string name, T value)
    {
        try
        {
            Directory.CreateDirectory(Folder);
            var path = PathFor(name);
            var temp = path + ".tmp";
            File.WriteAllText(temp, JsonSerializer.Serialize(value, Options));
            File.Move(temp, path, overwrite: true);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }
    }

    /// <summary>A safe file name for a drive or folder, like "C" or "Z".</summary>
    public static string KeyFor(string root)
    {
        var chars = PathText.Clean(root).Select(c => char.IsLetterOrDigit(c) ? c : '_').ToArray();
        return new string(chars).Trim('_');
    }
}
