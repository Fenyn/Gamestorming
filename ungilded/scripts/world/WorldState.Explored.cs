using System;
using System.Collections;
using System.Collections.Generic;

namespace Ungilded.World;

/// <summary>The ground the party has been near, by screen. The minimap draws only that.</summary>
public sealed partial class WorldState
{
    public Dictionary<string, ExploredTiles> Explored { get; } = new();

    /// <summary>What is explored of a screen of this size. A record of another size, from before its map changed, is dropped.</summary>
    public ExploredTiles ExploredOf(string screen, int width, int height)
    {
        if (Explored.TryGetValue(screen, out var tiles) && tiles.Width == width && tiles.Height == height) return tiles;
        return Explored[screen] = new ExploredTiles(width, height);
    }
}

/// <summary>One bit for each layout tile of a screen.</summary>
public sealed class ExploredTiles
{
    private readonly BitArray _bits;

    public int Width { get; }
    public int Height { get; }

    public ExploredTiles(int width, int height) : this(width, height, new BitArray(width * height)) { }

    private ExploredTiles(int width, int height, BitArray bits) => (Width, Height, _bits) = (width, height, bits);

    public bool Has(int x, int y) => _bits[y * Width + x];

    /// <summary>True when the tile was not explored before.</summary>
    public bool Add(int x, int y)
    {
        if (Has(x, y)) return false;
        return _bits[y * Width + x] = true;
    }

    /// <summary>"width x height : bits", as the save file holds it.</summary>
    public string Write()
    {
        var bytes = new byte[(_bits.Length + 7) / 8];
        _bits.CopyTo(bytes, 0);
        return $"{Width}x{Height}:{Convert.ToBase64String(bytes)}";
    }

    /// <summary>Null for text that <see cref="Write"/> did not make.</summary>
    public static ExploredTiles? Read(string text)
    {
        // The bits may hold an "x" too, so only the part before the colon is split.
        var parts = text.Split(':', 2);
        var size = parts[0].Split('x');
        if (parts.Length != 2 || size.Length != 2 || !int.TryParse(size[0], out int width) || !int.TryParse(size[1], out int height) || width <= 0 || height <= 0) return null;
        var bytes = new byte[parts[1].Length];
        if (!Convert.TryFromBase64String(parts[1], bytes, out int count) || count != (width * height + 7) / 8) return null;
        return new ExploredTiles(width, height, new BitArray(bytes[..count]) { Length = width * height });
    }
}
