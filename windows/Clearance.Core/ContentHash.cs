namespace Clearance.Core;

/// <summary>A 128-bit fingerprint of a file's bytes.</summary>
public readonly record struct Digest(ulong High, ulong Low);

/// <summary>
/// Reads files and boils their bytes down to a fingerprint: two FNV-1a
/// hashes side by side, so a chance match is practically impossible, with
/// no outside library. The same maths as the Mac app.
/// </summary>
public static class ContentHash
{
    const int Chunk = 1 << 20;

    /// <summary>Hashes the first and last bytes plus the length: a cheap first split.</summary>
    public static Digest? Sample(string path, long size, int sample = 16_384)
    {
        try
        {
            using var stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite, 1, FileOptions.None);
            var hasher = new Hasher128();
            hasher.Add((ulong)size);
            var buffer = new byte[sample];
            hasher.Add(buffer, ReadFull(stream, buffer));
            if (size > sample)
            {
                stream.Seek(Math.Max(size - sample, sample), SeekOrigin.Begin);
                hasher.Add(buffer, ReadFull(stream, buffer));
            }
            return hasher.Digest;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return null; }
    }

    /// <summary>Hashes the whole file. Null if it can't be read or the work was stopped.</summary>
    public static Digest? Full(string path, CancellationToken token = default)
    {
        try
        {
            using var stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite, 1, FileOptions.SequentialScan);
            var hasher = new Hasher128();
            var buffer = new byte[Chunk];
            while (true)
            {
                if (token.IsCancellationRequested) return null;
                var count = stream.Read(buffer, 0, buffer.Length);
                if (count == 0) break;
                hasher.Add(buffer, count);
            }
            return hasher.Digest;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return null; }
    }

    static int ReadFull(Stream stream, byte[] buffer)
    {
        var total = 0;
        while (total < buffer.Length)
        {
            var got = stream.Read(buffer, total, buffer.Length - total);
            if (got == 0) break;
            total += got;
        }
        return total;
    }

    /// <summary>Two FNV-1a 64 hashes with different starting points.</summary>
    sealed class Hasher128
    {
        const ulong Prime = 0x0000_0100_0000_01b3;
        ulong a = 0xcbf2_9ce4_8422_2325, b = 0x6c62_272e_07bb_0142;

        public void Add(ulong value)
        {
            for (var i = 0; i < 8; i++) Mix((byte)(value >> (8 * i)));
        }

        public void Add(byte[] bytes, int count)
        {
            ulong x = a, y = b;
            for (var i = 0; i < count; i++)
            {
                ulong value = bytes[i];
                x = unchecked((x ^ value) * Prime);
                y = unchecked((y ^ (value + 0x5b)) * Prime);
            }
            a = x; b = y;
        }

        void Mix(byte value)
        {
            a = unchecked((a ^ value) * Prime);
            b = unchecked((b ^ ((ulong)value + 0x5b)) * Prime);
        }

        public Digest Digest => new(a, b);
    }
}
