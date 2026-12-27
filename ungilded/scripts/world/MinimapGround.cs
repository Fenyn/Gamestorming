using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

public enum MinimapTile : byte
{
    Solid,
    Ground,
    Road,
    Water,
}

/// <summary>One built floor as the minimap knows it, in merged layout tiles: plain kinds of ground, lone trees and rocks left out,
/// and what the party has explored of it.</summary>
public sealed class MinimapGround
{
    /// <summary>Solid clumps under this many tiles are left out: outdoors a copse, elsewhere a pillar.</summary>
    private const int CopseTiles = 45, PillarTiles = 4;

    private readonly FloorPlan _plan;
    private readonly MinimapTile[,] _kinds;
    private readonly (ExploredTiles Tiles, int X, int Y)?[,] _explored;

    public int Width { get; }
    public int Height { get; }

    public MinimapGround(FloorPlan plan, WorldState state)
    {
        _plan = plan;
        (Width, Height) = (plan.Layout.Width, plan.Layout.Height);
        _kinds = new MinimapTile[Width, Height];
        _explored = new (ExploredTiles, int, int)?[Width, Height];
        // Roads stand out only from grass. In a street everything is paved or trodden.
        var ground = Tiles().Where(t => plan.Layout.GetTile(t.X, t.Y) == TileRole.Ground).ToList();
        bool green = ground.Count(t => plan.Layout.GetSurface(t.X, t.Y) == SurfaceType.Grass) > ground.Count / 2;
        foreach (var (x, y) in Tiles())
        {
            _kinds[x, y] = Kind(plan.Layout, x, y, green);
            var global = new PF2eVec(x + plan.Origin.x, y + plan.Origin.y);
            if (plan.RoomAt(global) is not { } screen) continue;
            var (offset, size) = (plan.Offsets[screen], plan.Screens[screen].Layout);
            _explored[x, y] = (state.ExploredOf(screen, size.Width, size.Height), global.x - offset.x, global.y - offset.y);
        }
        ClearClumps(green ? CopseTiles : PillarTiles);
    }

    public MinimapTile At(int x, int y) => Inside(x, y) ? _kinds[x, y] : MinimapTile.Solid;

    public bool Explored(int x, int y) => Inside(x, y) && _explored[x, y] is { } at && at.Tiles.Has(at.X, at.Y);

    public IEnumerable<(int X, int Y)> Tiles()
    {
        for (int y = 0; y < Height; y++)
            for (int x = 0; x < Width; x++) yield return (x, y);
    }

    /// <summary>Uncover the ground within <paramref name="radius"/> tiles that the party can get to or see across water, so nothing
    /// shows through a wall. A tile of <paramref name="shut"/> is seen and stops the way. True when anything is new.</summary>
    public bool Uncover(PF2eVec global, float radius, IReadOnlySet<(int X, int Y)> shut)
    {
        var start = _plan.Merged(global);
        if (!Inside(start.x, start.y)) return false;
        bool any = false;
        var seen = new HashSet<(int, int)> { (start.x, start.y) };
        var next = new Queue<(int X, int Y)>(seen.Select(t => (t.Item1, t.Item2)));
        while (next.TryDequeue(out var tile))
        {
            if (_explored[tile.X, tile.Y] is { } at) any |= at.Tiles.Add(at.X, at.Y);
            if (shut.Contains(tile)) continue;
            foreach (var step in FloorPlan.Sides)
            {
                var (x, y) = (tile.X + step.x, tile.Y + step.y);
                if (At(x, y) == MinimapTile.Solid || new Vector2(x - start.x, y - start.y).Length() > radius) continue;
                if (seen.Add((x, y))) next.Enqueue((x, y));
            }
        }
        return any;
    }

    private bool Inside(int x, int y) => x >= 0 && y >= 0 && x < Width && y < Height;

    private static MinimapTile Kind(MapLayout layout, int x, int y, bool green) => layout.GetTile(x, y) switch
    {
        TileRole.Empty or TileRole.Wall or TileRole.Cover => MinimapTile.Solid,
        TileRole.Water => MinimapTile.Water,
        TileRole.Bridge when green => MinimapTile.Road,
        _ => green && layout.GetSurface(x, y) == SurfaceType.Dirt ? MinimapTile.Road : MinimapTile.Ground,
    };

    private void ClearClumps(int under)
    {
        var seen = new HashSet<(int, int)>();
        foreach (var from in Tiles())
        {
            if (_kinds[from.X, from.Y] != MinimapTile.Solid || !seen.Add(from)) continue;
            var clump = new List<(int X, int Y)> { from };
            for (int i = 0; i < clump.Count; i++)
                foreach (var step in FloorPlan.Sides)
                {
                    var (x, y) = (clump[i].X + step.x, clump[i].Y + step.y);
                    if (Inside(x, y) && _kinds[x, y] == MinimapTile.Solid && seen.Add((x, y))) clump.Add((x, y));
                }
            if (clump.Count >= under || clump.Any(t => t.X == 0 || t.Y == 0 || t.X == Width - 1 || t.Y == Height - 1)) continue;
            foreach (var (x, y) in clump) _kinds[x, y] = MinimapTile.Ground;
        }
    }
}
