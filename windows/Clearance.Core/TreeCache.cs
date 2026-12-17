namespace Clearance.Core;

/// <summary>
/// Saves a finished scan to a small binary file and reads it back, so the
/// app opens straight onto the last map instead of scanning every time.
/// </summary>
public static class TreeCache
{
    const int Version = 1;

    public sealed record Saved(Node Root, DateTime ScannedAt, int Unreadable);

    public static void Write(string path, Node root, DateTime scannedAt, int unreadable)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        var temp = path + ".tmp";
        using (var stream = File.Create(temp))
        using (var writer = new BinaryWriter(stream))
        {
            writer.Write(Version);
            writer.Write(scannedAt.ToBinary());
            writer.Write(unreadable);
            WriteNode(writer, root);
        }
        File.Move(temp, path, overwrite: true);
    }

    public static Saved? Read(string path)
    {
        try
        {
            if (!File.Exists(path)) return null;
            using var stream = File.OpenRead(path);
            using var reader = new BinaryReader(stream);
            if (reader.ReadInt32() != Version) return null;
            var at = DateTime.FromBinary(reader.ReadInt64());
            var unreadable = reader.ReadInt32();
            return new Saved(ReadNode(reader), at, unreadable);
        }
        catch (Exception e) when (e is IOException or EndOfStreamException or UnauthorizedAccessException or ArgumentException)
        {
            return null;
        }
    }

    static void WriteNode(BinaryWriter w, Node node)
    {
        w.Write(node.Name);
        w.Write((byte)node.Kind);
        w.Write(node.Size);
        w.Write(node.Allocated);
        w.Write(node.ItemCount);
        w.Write(node.Modified.ToBinary());
        w.Write(node.IsReadable);
        w.Write(node.Children.Count);
        foreach (var child in node.Children) WriteNode(w, child);
    }

    static Node ReadNode(BinaryReader r)
    {
        var node = new Node(r.ReadString(), (NodeKind)r.ReadByte())
        {
            Size = r.ReadInt64(), Allocated = r.ReadInt64(), ItemCount = r.ReadInt64(),
            Modified = DateTime.FromBinary(r.ReadInt64()), IsReadable = r.ReadBoolean(),
        };
        var count = r.ReadInt32();
        if (count < 0 || count > 10_000_000) throw new IOException("Bad cache");
        for (var i = 0; i < count; i++) node.AddChild(ReadNode(r));
        return node;
    }
}
