using System;
using System.Collections.Generic;
using PF2e.MapGen;

namespace Ungilded.Terrain;

/// <summary>
/// Floor a field sinks well below the foot of the walls around it (a chamber under a walkway). A stub
/// at the walkway's height would still hide it, so the masonry beside it cuts down to a stub over the
/// sunken floor, and the cut runs further toward the camera. A wall that also holds up higher ground
/// or water keeps its own stub. Flooded floor is out of sight, so no wall cuts down to it until it is
/// dry (<see cref="WithFlood"/>).
/// </summary>
public sealed partial class CutawayMap
{
    private const int NotSunk = int.MaxValue;

    private IReadOnlySet<(int X, int Y)>? _flooded;

    /// <summary>This map rebuilt for water that stands over <paramref name="tiles"/> (layout
    /// coordinates), or over none. Stubs change height, so the meshes have to be drawn again.</summary>
    public CutawayMap WithFlood(IReadOnlySet<(int X, int Y)>? tiles)
        => Build(_layout, _wallHeightUnits, _board, _standing, _stubOnly, _minRevealDepth, _maxFrontDepth, _maxBayWidth, _floorInView, tiles, _blocksArePillars);

    /// <summary>Wall tile (x, y) cuts down to sunken floor, below its own foot.</summary>
    public bool IsSunk(int x, int y) => _sunkFloor[y * Width + x] != NotSunk;

    /// <summary>Corner units a floor lies below a wall's foot before the wall counts it as sunken: 1 m.</summary>
    private const int SunkUnits = 8;

    /// <summary>Height of a stub over sunken floor, corner units (0.25 m): lower than <see cref="StubUnits"/>,
    /// so it clears the water that lies under the floor's own level.</summary>
    private const int SunkStubUnits = 2;

    /// <summary>Corner units a sight line at the follow camera's 42 degrees climbs over one tile: 0.9 m.</summary>
    private const float UnitsPerTile = 7.2f;

    /// <summary>Tiles of masonry in front of wall tile (x, y) that are cut with it: more where the
    /// floor it hides is sunken.</summary>
    private int FrontDepth(int x, int y)
    {
        int floor = _sunkFloor[y * Width + x];
        return floor == NotSunk ? _maxFrontDepth : DepthOver(x, y, floor);
    }

    private int DepthOver(int x, int y, int floor) => _maxFrontDepth + (int)((FootOf(x, y) - floor) / UnitsPerTile);

    private int FootOf(int x, int y) => _layout.GetCornerHeights(x, y).MaxHeight - _wallHeightUnits;

    /// <summary>Tile (fx, fy) lies as low as the sunken floor wall tile (x, y) can hide.</summary>
    private bool IsSunkFor(int x, int y, int fx, int fy)
        => _layout.IsInBounds(fx, fy) && _layout.GetCornerHeights(fx, fy).MaxHeight <= _sunkFloor[y * Width + x] + StubUnits;

    /// <summary>Find the walls within reach of sunken floor, through masonry, and lower their stubs to it.</summary>
    private void LowerStubs()
    {
        var steps = new int[Width * Height];
        var queue = new Queue<(int X, int Y)>();
        for (int y = 0; y < Height; y++)
            for (int x = 0; x < Width; x++)
                if (Dry(x, y) || LowestDryNear(x, y) != null) queue.Enqueue((x, y));
        while (queue.Count > 0)
        {
            var (x, y) = queue.Dequeue();
            int at = y * Width + x;
            bool open = _sunkFloor[at] == NotSunk;
            int floor = !open ? _sunkFloor[at] : Dry(x, y) ? _layout.GetCornerHeights(x, y).MaxHeight : LowestDryNear(x, y)!.Value;
            for (int oy = -1; oy <= 1; oy++)
                for (int ox = -1; ox <= 1; ox++)
                {
                    int nx = x + ox, ny = y + oy;
                    if (!_layout.IsInBounds(nx, ny)) continue;
                    int next = ny * Width + nx;
                    if (!_cuttable[next] || _sunkFloor[next] <= floor || FootOf(nx, ny) - floor < SunkUnits) continue;
                    int step = open ? 1 : steps[at] + 1;
                    if (step > DepthOver(nx, ny, floor) + 1 || HoldsUp(nx, ny, floor)) continue;
                    _sunkFloor[next] = floor;
                    steps[next] = step;
                    queue.Enqueue((nx, ny));
                }
        }
        for (int i = 0; i < _sunkFloor.Length; i++)
            if (_sunkFloor[i] != NotSunk) _stubTops[i] = _sunkFloor[i] + SunkStubUnits;
    }

    /// <summary>The lowest floor that touches water tile (x, y) and stands no lower than it, straight
    /// or diagonally: the wall on the water's far side hides that floor. Null for any other tile.</summary>
    private int? LowestDryNear(int x, int y)
    {
        if (_layout.GetTile(x, y) != TileRole.Water) return null;
        int? lowest = null;
        int water = _layout.GetCornerHeights(x, y).MaxHeight;
        for (int oy = -1; oy <= 1; oy++)
            for (int ox = -1; ox <= 1; ox++)
                if (Dry(x + ox, y + oy) && _layout.GetCornerHeights(x + ox, y + oy).MaxHeight is var floor && floor >= water)
                    lowest = Math.Min(lowest ?? int.MaxValue, floor);
        return lowest;
    }

    private bool Dry(int x, int y) => Open(_layout, x, y) && _layout.GetTile(x, y) != TileRole.Water
        && _flooded?.Contains((x, y)) != true;

    /// <summary>Open ground or water beside wall tile (x, y) lies above a stub over <paramref name="floor"/>.</summary>
    private bool HoldsUp(int x, int y, int floor)
    {
        foreach (var (dx, dy) in Directions)
            if (Open(_layout, x + dx, y + dy) && _layout.GetCornerHeights(x + dx, y + dy).MaxHeight > floor + StubUnits) return true;
        return false;
    }

    /// <summary>The highest floor, water left out, on a side of wall tile (x, y).</summary>
    private int? HighestDryBeside(int x, int y)
    {
        int? highest = null;
        foreach (var (dx, dy) in Directions)
            if (Dry(x + dx, y + dy)) highest = Math.Max(highest ?? int.MinValue, _layout.GetCornerHeights(x + dx, y + dy).MaxHeight);
        return highest;
    }
}
