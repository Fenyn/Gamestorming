using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Terrain;

/// <summary>What the open room rule reads (<see cref="TerrainCutaway.OpenRoom"/>): the floor kept in view, and the
/// height a sight line may sink to over each tile.</summary>
public sealed partial class CutawayMap
{
    /// <summary>By tile, whether its floor is kept in view: the floor the map cuts for, on the board. A pillar
    /// beside such floor counts with it. A shallow bay (<see cref="FindBays"/>) is left out unless it is one of
    /// <paramref name="openBays"/>, so a chest in an alcove stays a little hidden until a figure is in there.</summary>
    public bool[] KeptInView(IReadOnlySet<int> openBays)
    {
        var kept = new bool[Width * Height];
        for (int y = 0; y < Height; y++)
            for (int x = 0; x < Width; x++)
                kept[y * Width + x] = Kept(x, y) || (IsPillar(x, y) && Directions.Any(d => Kept(x + d.X, y + d.Y)));
        return kept;

        bool Kept(int x, int y) => _layout.IsInBounds(x, y) && _shown[y * Width + x] && _board.Contains(x, y)
            && (_bay[y * Width + x] < 0 || openBays.Contains(_bay[y * Width + x]));
    }

    /// <summary>The number of the bay tile (x, y) lies in, or -1.</summary>
    public int BayAt(int x, int y) => _layout.IsInBounds(x, y) ? _bay[y * Width + x] : -1;

    /// <summary>Corner height under which nothing of tile (x, y) is in the open: its floor or, for a wall, its
    /// foot. Flooded floor counts as high as the channels, which the flood is level with.</summary>
    public int GroundOf(int x, int y)
    {
        int i = y * Width + x;
        if (Open(_layout, x, y))
        {
            int own = _layout.GetCornerHeights(x, y).MinHeight;
            return _flooded?.Contains((x, y)) == true ? Math.Max(own, FloodLevel()) : own;
        }
        if (_sunkFloor[i] != NotSunk) return _sunkFloor[i];
        if (_cuttable[i] || _lowWall[i] >= 0) return _stubTops[i] - (_deep[i] ? 0 : StubUnits);
        return LowestOpenBeside(_layout, x, y) ?? FootOf(x, y);
    }

    private int? _floodLevel;

    private int FloodLevel()
    {
        if (_floodLevel is { } known) return known;
        int level = int.MinValue;
        for (int y = 0; y < Height; y++)
            for (int x = 0; x < Width; x++)
                if (_board.Contains(x, y) && _layout.GetTile(x, y) == PF2e.MapGen.TileRole.Water && !_flooded!.Contains((x, y)))
                    level = Math.Max(level, _layout.GetCornerHeights(x, y).MinHeight);
        _floodLevel = level;
        return level;
    }

    /// <summary>The first masonry the cut can lower that a ray meets as it is drawn, or null when it clears it all.
    /// <paramref name="gone"/> tells whether the block of a tile is cut away over its stub at a distance along the
    /// ray. Positions are in layout space, as in <see cref="Blockers"/>.</summary>
    public float? FirstDrawn((float X, float Y, float Z) from, (float X, float Y, float Z) direction, float heightScale,
        Func<int, int, float, bool> gone)
    {
        foreach (var (x, y, enter, exit) in Crossed(from, direction))
        {
            if (!CanReveal(x, y)) continue;
            if (Meets(WallTop(x, y)) is not { } wall) continue;
            if (!gone(x, y, wall)) return wall;
            if (Meets(StubTop(x, y)) is { } stub) return stub;

            float? Meets(int units)
            {
                float top = units * heightScale;
                if (from.Y + direction.Y * enter <= top) return enter;
                return from.Y + direction.Y * exit <= top ? (top - from.Y) / direction.Y : null;
            }
        }
        return null;
    }

    /// <summary>The tiles a ray crosses, in order, with the distances it enters and leaves each at.</summary>
    private IEnumerable<(int X, int Y, float Enter, float Exit)> Crossed((float X, float Y, float Z) from, (float X, float Y, float Z) direction)
    {
        float enter = 0f, leave = float.PositiveInfinity;
        if (!Clip(from.X, direction.X, Width, ref enter, ref leave) || !Clip(from.Z, direction.Z, Height, ref enter, ref leave)) yield break;
        int x = Math.Clamp((int)MathF.Floor(from.X + direction.X * enter), 0, Width - 1);
        int y = Math.Clamp((int)MathF.Floor(from.Z + direction.Z * enter), 0, Height - 1);
        int stepX = direction.X < 0f ? -1 : 1, stepY = direction.Z < 0f ? -1 : 1;
        while (x >= 0 && y >= 0 && x < Width && y < Height && enter <= leave)
        {
            float outX = direction.X == 0f ? float.PositiveInfinity : (x + (stepX > 0 ? 1 : 0) - from.X) / direction.X;
            float outY = direction.Z == 0f ? float.PositiveInfinity : (y + (stepY > 0 ? 1 : 0) - from.Z) / direction.Z;
            float exit = MathF.Min(outX, outY);
            yield return (x, y, enter, exit);
            if (float.IsPositiveInfinity(exit)) yield break;
            enter = exit;
            if (outX <= outY) x += stepX;
            else y += stepY;
        }
    }
}
