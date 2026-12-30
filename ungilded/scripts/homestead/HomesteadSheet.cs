using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using Ungilded.World;

namespace Ungilded.Homestead;

public enum SheetTile : byte { None, Grass, Road, Paving, Water, Bank, Bridge, Trees, Rock, Soil, Fence }

/// <summary>A small picture on the map. <paramref name="At"/> is its middle and <paramref name="Plot"/> the ground of a building, in tiles of the shared grid.</summary>
public sealed record SheetMark(string Mark, string Title, Vector2 At, Rect2 Plot = default);

/// <summary>What the large map shows today, read from the maps and the save: the ground of the maps the party has been on, what stands there and what
/// shuts a road. Places are in tiles of the grid the maps share.</summary>
public sealed class HomesteadSheet
{
    /// <summary>The widest water a road can be cut by.</summary>
    private const int FordTiles = 5;
    private const int ShoreTiles = 3;
    private const int DeepTiles = 12, EndTiles = 6;

    private readonly SheetTile[,] _tiles;
    private readonly HashSet<(int, int)> _trees = new();
    private readonly Dictionary<(int, int), int> _depth = new();
    private readonly Dictionary<(int, int), float> _ends = new();
    private readonly List<SheetMark> _marks = new();

    public Rect2I Area { get; }
    public IReadOnlyList<Rect2I> Maps { get; }
    public IReadOnlyList<SheetMark> Marks => _marks;

    /// <summary>Lone trees that stand on open ground.</summary>
    public IReadOnlyCollection<(int X, int Y)> Trees => _trees;

    /// <param name="area">The part of the grid the sheet covers.</param>
    public HomesteadSheet(Rect2I area, FieldSegment field, HomesteadState state, HomesteadMap[] maps, BuildingSites sites, HomesteadLandmark[] landmarks,
        FarmPlace[] fallen, HomesteadMap fallenOn, HomesteadMap farm, MapMarks marks)
    {
        Area = area;
        _tiles = new SheetTile[area.Size.X, area.Size.Y];
        var seen = new Dictionary<string, Rect2I>();
        foreach (var map in maps.Where(map => state.World.Explored.ContainsKey(map.Screen)))
        {
            var plan = field.World.PlanOf(map.Screen);
            var (at, layout) = (plan.Offsets[map.Screen], plan.Screens[map.Screen].Layout);
            seen[map.Screen] = new Rect2I(at.x, at.y, layout.Width, layout.Height);
            ReadGround(layout, seen[map.Screen].Position);
        }
        Maps = seen.Values.ToArray();
        foreach (var map in Maps) Soften(map);
        Vector2 Place(HomesteadMap map, Node3D node) => map.ToLocal(node.GlobalPosition) is var here ? seen[map.Screen].Position + new Vector2(here.X, here.Z) : default;

        if (seen.TryGetValue(farm.Screen, out var fields)) ReadFarm(state, fields.Position, marks);
        foreach (var site in sites.Sites)
            if (seen.TryGetValue(site.Screen, out var map) && marks.Projects.TryGetValue(site.Project, out string? picture) && state.Buildings[site.Project].Stage > 0)
            {
                var plot = new Rect2(site.Ground.Position + map.Position, site.Ground.Size);
                _marks.Add(new(picture, state.Buildings.Data.Project(site.Project).Name, plot.GetCenter(), plot));
            }
        foreach (var place in landmarks.Where(place => seen.ContainsKey(place.Map.Screen))) _marks.Add(new(place.Mark, place.Title, Place(place.Map, place)));

        foreach (var map in maps.Where(map => seen.ContainsKey(map.Screen) && map.Spots != null))
            foreach (var shut in map.Spots!.All.Where(spot => marks.Kinds.ContainsKey(spot.Kind) && !state.Gathered.IsGone(map.Spots.Map, spot.SpotId, state.Clock.Day)).GroupBy(spot => spot.Kind))
                AddShut(marks.Kinds[shut.Key], shut.Select(spot => Place(map, spot)));
        if (seen.ContainsKey(fallenOn.Screen)) AddShut(marks.Fallen, fallen.Where(tree => !state.Felled.Contains(tree.Project)).Select(tree => Place(fallenOn, tree)));
        foreach (var site in sites.Sites)
            if (marks.Crossings.TryGetValue(site.Project, out string? cut) && state.Buildings[site.Project].Stage == 0 && seen.TryGetValue(site.Screen, out var map)) AddShut(cut, Fords(map));
    }

    public SheetTile At(int x, int y) => new Vector2I(x, y) - Area.Position is var at && at.X >= 0 && at.Y >= 0 && at.X < Area.Size.X && at.Y < Area.Size.Y ? _tiles[at.X, at.Y] : SheetTile.None;

    private void Set(int x, int y, SheetTile tile)
    {
        if (Area.HasPoint(new(x, y))) _tiles[x - Area.Position.X, y - Area.Position.Y] = tile;
    }

    private void ReadGround(MapLayout layout, Vector2I at)
    {
        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++) Set(at.X + x, at.Y + y, Kind(layout, x, y) is var kind && kind == SheetTile.Bank && !ByWater(layout, x, y) ? SheetTile.Rock : kind);
    }

    /// <summary>How deep a tile of broken stone lies behind the nearest open ground, up to <see cref="DeepTiles"/>. Woods take over there.</summary>
    public int StoneDepth(int x, int y) => _depth.GetValueOrDefault((x, y), DeepTiles);

    /// <summary>Whether a stream runs under trees here, close to the edge of a map whose neighbor does not go on with it.</summary>
    public float StreamEnd(int x, int y) => _ends.GetValueOrDefault((x, y), 1f);

    private void Soften(Rect2I map)
    {
        for (int x = map.Position.X; x < map.End.X; x++)
            foreach (var (edge, step) in new[] { (map.Position.Y, -1), (map.End.Y - 1, 1) })
            {
                if (At(x, edge) != SheetTile.Water || At(x, edge + step) is SheetTile.None or SheetTile.Water or SheetTile.Bridge) continue;
                for (int back = 0; back < EndTiles; back++)
                    if (At(x, edge - step * back) == SheetTile.Water) _ends[(x, edge - step * back)] = (back + 0.5f) / EndTiles;
            }
        var next = new Queue<(int X, int Y)>();
        for (int y = map.Position.Y; y < map.End.Y; y++)
            for (int x = map.Position.X; x < map.End.X; x++)
                if (At(x, y) is SheetTile.Grass or SheetTile.Road or SheetTile.Paving) next.Enqueue((x, y));
        while (next.TryDequeue(out var from))
        {
            int depth = _depth.GetValueOrDefault(from) + 1;
            foreach (var to in new[] { (from.X + 1, from.Y), (from.X - 1, from.Y), (from.X, from.Y + 1), (from.X, from.Y - 1) })
                if (depth < DeepTiles && At(to.Item1, to.Item2) == SheetTile.Rock && _depth.TryAdd(to, depth)) next.Enqueue(to);
        }
    }

    /// <summary>Rough ground is mud by water and broken stone elsewhere.</summary>
    private static bool ByWater(MapLayout layout, int x, int y)
    {
        for (int ny = Math.Max(0, y - ShoreTiles); ny <= Math.Min(layout.Height - 1, y + ShoreTiles); ny++)
            for (int nx = Math.Max(0, x - ShoreTiles); nx <= Math.Min(layout.Width - 1, x + ShoreTiles); nx++)
                if (layout.GetTile(nx, ny) == TileRole.Water) return true;
        return false;
    }

    private static SheetTile Kind(MapLayout layout, int x, int y) => (layout.GetTile(x, y), layout.GetSurface(x, y)) switch
    {
        (TileRole.Water, _) => SheetTile.Water,
        (TileRole.Bridge, _) => SheetTile.Bridge,
        (TileRole.DifficultTerrain, _) => SheetTile.Bank,
        (TileRole.Empty or TileRole.Wall or TileRole.Cover, _) => SheetTile.Trees,
        (_, SurfaceType.Dirt) => SheetTile.Road,
        (_, SurfaceType.Stone) => SheetTile.Paving,
        _ => SheetTile.Grass,
    };

    /// <summary>The farm as the player keeps it: its trees, the tilled squares and what was put there.</summary>
    private void ReadFarm(HomesteadState state, Vector2I at, MapMarks marks)
    {
        foreach (var (x, y, kind) in state.Farm.Wild)
            if (kind is "tree" or "old_tree") _trees.Add((at.X + x, at.Y + y));
        foreach (var square in state.Farm.Tilled) Set(at.X + square.X, at.Y + square.Y, SheetTile.Soil);
        foreach (var thing in state.Farm.Layout.Things)
        {
            var kind = state.Farm.Layout.KindOf(thing);
            var (wide, deep) = FarmLayout.SizeOf(kind, thing.Turn);
            var plot = new Rect2(at.X + thing.X, at.Y + thing.Y, wide, deep);
            if (marks.Things.TryGetValue(kind.Id, out string? picture)) _marks.Add(new(picture, kind.Name, plot.GetCenter(), plot));
            else if (kind.Flat) Set(at.X + thing.X, at.Y + thing.Y, SheetTile.Road);
            else if (kind.Joins != JoinKind.None) Set(at.X + thing.X, at.Y + thing.Y, SheetTile.Fence);
        }
        foreach (var shut in state.Farm.Wild.Where(wild => marks.Kinds.ContainsKey(wild.Kind)).GroupBy(wild => wild.Kind))
            AddShut(marks.Kinds[shut.Key], shut.Select(wild => new Vector2(at.X + wild.X + 0.5f, at.Y + wild.Y + 0.5f)));
    }

    /// <summary>One picture in the middle of all that shuts the same road.</summary>
    private void AddShut(string picture, IEnumerable<Vector2> places)
    {
        var all = places.ToArray();
        if (all.Length > 0) _marks.Add(new(picture, "", all.Aggregate(Vector2.Zero, (sum, place) => sum + place) / all.Length));
    }

    /// <summary>The water that cuts a road from west to east.</summary>
    private IEnumerable<Vector2> Fords(Rect2I map)
    {
        for (int y = map.Position.Y; y < map.End.Y; y++)
            for (int x = map.Position.X; x < map.End.X; x++)
            {
                if (At(x, y) != SheetTile.Water || At(x - 1, y) != SheetTile.Road) continue;
                int wide = 1;
                while (At(x + wide, y) == SheetTile.Water) wide++;
                if (wide <= FordTiles && At(x + wide, y) == SheetTile.Road) yield return new Vector2(x + wide / 2f, y + 0.5f);
            }
    }
}
