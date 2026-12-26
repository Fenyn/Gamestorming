using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.MapGen;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// Places several field screens in one world and merges their layouts (contract:
/// <c>engineering/screens.md</c>, "Segments"). An authored offset places a screen. A screen with no
/// authored offset is placed from a placed neighbour: across the seam for an edge exit, east of the
/// placed bounding box with a <see cref="JumpGapTiles"/> gap for a jump. Every seam is then checked:
/// the two exit tiles must sit side by side across the edge.
/// </summary>
public static class SegmentLayout
{
    /// <summary>Empty tiles between the placed bounding box and a screen auto-placed for a jump.</summary>
    public const int JumpGapTiles = 4;

    /// <summary>Place and merge the screens of one floor. An exit whose target is one of
    /// <paramref name="elsewhere"/> (screens on other floors) is a climb, not a pending link;
    /// <see cref="WorldPlan.Build"/> checks it. <paramref name="anchored"/> are offsets placed from a
    /// climb on another floor rather than authored; they warn like any auto-placement.</summary>
    public static FloorPlan Build(
        IReadOnlyList<ScreenDefinition> screens, IReadOnlyDictionary<string, PF2eVec> authored, string startId,
        IReadOnlyCollection<string>? elsewhere = null, IReadOnlyDictionary<string, PF2eVec>? anchored = null)
    {
        var floors = screens.Select(s => s.Floor).Distinct().ToList();
        if (floors.Count > 1)
            throw new InvalidOperationException($"One floor's layout got screens on floors {string.Join(", ", floors)}.");
        var byId = new Dictionary<string, ScreenDefinition>();
        foreach (var screen in screens)
        {
            if (!byId.TryAdd(screen.Layout.Name, screen))
                throw new InvalidOperationException($"Segment lists screen '{screen.Layout.Name}' twice.");
            CheckIds(screen);
        }
        if (!byId.ContainsKey(startId))
            throw new InvalidOperationException($"Segment start screen '{startId}' is not in the segment.");

        var order = new List<string> { startId };
        order.AddRange(byId.Keys.Where(id => id != startId));

        var offsets = new Dictionary<string, PF2eVec>();
        foreach (var (id, offset) in authored)
        {
            if (!byId.ContainsKey(id))
                throw new InvalidOperationException($"Segment Offsets names screen '{id}', which is not in the segment.");
            offsets[id] = offset;
        }

        var autoPlaced = new List<string>();
        if (anchored != null)
            foreach (var (id, offset) in anchored)
                if (byId.ContainsKey(id) && !offsets.ContainsKey(id)) AutoPlace(id, offset, offsets, autoPlaced);
        PlaceRest(order, byId, offsets, autoPlaced);

        var rooms = order.ToDictionary(id => id, id => Rect(byId[id], offsets[id]));
        var (links, pending) = Links(order, byId, offsets, elsewhere ?? Array.Empty<string>());
        CheckOverlap(order, byId, offsets);

        var (layout, origin) = Merge(order, byId, offsets, rooms, byId[startId]);
        return new FloorPlan
        {
            Floor = floors.Count == 0 ? 0 : floors[0],
            Layout = layout,
            Origin = origin,
            Screens = byId,
            Offsets = offsets,
            Rooms = rooms,
            Links = links,
            Pending = pending,
            AutoPlaced = autoPlaced,
        };
    }

    /// <summary>The step from an exit tile across the screen edge it stands on, or null when the
    /// tile is not on an edge.</summary>
    public static PF2eVec? EdgeStep(ScreenDefinition screen, PF2eVec tile)
    {
        if (tile.y == 0) return new PF2eVec(0, -1);
        if (tile.y == screen.Height - 1) return new PF2eVec(0, 1);
        if (tile.x == 0) return new PF2eVec(-1, 0);
        if (tile.x == screen.Width - 1) return new PF2eVec(1, 0);
        return null;
    }

    private static void PlaceRest(List<string> order, Dictionary<string, ScreenDefinition> byId,
        Dictionary<string, PF2eVec> offsets, List<string> autoPlaced)
    {
        while (offsets.Count < order.Count)
        {
            if (!PlaceFromNeighbour(order, byId, offsets, autoPlaced))
            {
                string id = order.First(id => !offsets.ContainsKey(id));
                AutoPlace(id, offsets.Count == 0 ? new PF2eVec(0, 0) : EastOfPlaced(byId, offsets), offsets, autoPlaced);
            }
        }
    }

    /// <summary>Place one unplaced screen that a placed screen's exit leads to. False when none does.</summary>
    private static bool PlaceFromNeighbour(List<string> order, Dictionary<string, ScreenDefinition> byId,
        Dictionary<string, PF2eVec> offsets, List<string> autoPlaced)
    {
        foreach (var id in order)
        {
            if (!offsets.TryGetValue(id, out var offset)) continue;
            var screen = byId[id];
            foreach (var exit in screen.Exits)
            {
                if (exit.LeavesField || offsets.ContainsKey(exit.TargetScreen)
                    || !byId.TryGetValue(exit.TargetScreen, out var target)) continue;

                var step = EdgeStep(screen, exit.Tile);
                var position = step is { } s
                    ? Add(Add(offset, exit.Tile), Sub(s, FindExit(target, exit.TargetExit, id, exit.Id).Tile))
                    : EastOfPlaced(byId, offsets);
                AutoPlace(exit.TargetScreen, position, offsets, autoPlaced);
                return true;
            }
        }
        return false;
    }

    private static void AutoPlace(string id, PF2eVec offset, Dictionary<string, PF2eVec> offsets, List<string> autoPlaced)
    {
        offsets[id] = offset;
        autoPlaced.Add($"SEGMENT AUTO-PLACED {id} at ({offset.x}, {offset.y}); add it to Offsets");
    }

    private static PF2eVec EastOfPlaced(Dictionary<string, ScreenDefinition> byId, Dictionary<string, PF2eVec> offsets)
    {
        int right = int.MinValue, top = int.MaxValue;
        foreach (var (id, offset) in offsets)
        {
            right = Math.Max(right, offset.x + byId[id].Width);
            top = Math.Min(top, offset.y);
        }
        return new PF2eVec(right + JumpGapTiles, top);
    }

    private static (List<SegmentLink>, List<string>) Links(List<string> order,
        Dictionary<string, ScreenDefinition> byId, Dictionary<string, PF2eVec> offsets, IReadOnlyCollection<string> elsewhere)
    {
        var links = new List<SegmentLink>();
        var pending = new List<string>();
        foreach (var id in order)
        {
            var screen = byId[id];
            foreach (var exit in screen.Exits)
            {
                if (exit.LeavesField)
                {
                    links.Add(new SegmentLink(id, exit.Id, "", "", SegmentLinkKind.Leave));
                    continue;
                }
                if (elsewhere.Contains(exit.TargetScreen))
                {
                    links.Add(new SegmentLink(id, exit.Id, exit.TargetScreen, exit.TargetExit, exit.Doorway ? SegmentLinkKind.Doorway : SegmentLinkKind.Climb));
                    continue;
                }
                if (!byId.TryGetValue(exit.TargetScreen, out var target))
                {
                    pending.Add($"{id}:{exit.Id} -> {exit.TargetScreen}:{exit.TargetExit} is pending; that screen is not in the segment");
                    continue;
                }

                var arrival = FindExit(target, exit.TargetExit, id, exit.Id);
                var kind = SegmentLinkKind.Jump;
                if (EdgeStep(screen, exit.Tile) is { } step)
                {
                    CheckSeam(id, screen, exit, offsets[id], step, target, arrival, offsets[exit.TargetScreen]);
                    kind = SegmentLinkKind.Seam;
                }
                links.Add(new SegmentLink(id, exit.Id, exit.TargetScreen, exit.TargetExit, kind));
            }
        }
        return (links, pending);
    }

    private static void CheckSeam(string id, ScreenDefinition source, ScreenExitData exit, PF2eVec offset, PF2eVec step,
        ScreenDefinition target, ScreenExitData arrival, PF2eVec targetOffset)
    {
        string name = $"{id}:{exit.Id} -> {exit.TargetScreen}:{arrival.Id}";
        if (EdgeStep(target, arrival.Tile) == null)
            throw new InvalidOperationException(
                $"Segment seam {name}: {id}:{exit.Id} is on an edge but {exit.TargetScreen}:{arrival.Id} at tile ({arrival.Tile.x}, {arrival.Tile.y}) is not.");

        var from = Add(offset, exit.Tile);
        var to = Add(targetOffset, arrival.Tile);
        var expected = Add(from, step);
        if (to.x != expected.x || to.y != expected.y)
            throw new InvalidOperationException(
                $"Segment seam {name}: exit tiles at global ({from.x}, {from.y}) and ({to.x}, {to.y}) are not adjacent; "
                + $"{exit.TargetScreen}:{arrival.Id} should be at ({expected.x}, {expected.y}), gap ({to.x - expected.x}, {to.y - expected.y}).");

        float here = FloorUnits(source, exit.Tile), there = FloorUnits(target, arrival.Tile);
        if (here != there)
            throw new InvalidOperationException(
                $"Segment seam {name}: floor levels differ across the seam, {here} and {there} corner units.");
    }

    /// <summary>Floor height at a tile's centre, corner units.</summary>
    private static float FloorUnits(ScreenDefinition screen, PF2eVec tile) =>
        screen.Layout.GetCornerHeights(tile.x, tile.y).SampleSurfaceHeight(0.5f, 0.5f);

    /// <summary>Exit ids and spot ids are each unique within a screen.</summary>
    private static void CheckIds(ScreenDefinition screen)
    {
        string id = screen.Layout.Name;
        foreach (var group in screen.Exits.GroupBy(e => e.Id).Where(g => g.Count() > 1))
            throw new InvalidOperationException($"Screen '{id}' has {group.Count()} exits with id '{group.Key}'.");
        foreach (var group in screen.Spots.GroupBy(s => s.Id).Where(g => g.Count() > 1))
            throw new InvalidOperationException($"Screen '{id}' has {group.Count()} spots with id '{group.Key}'.");
    }

    private static ScreenExitData FindExit(ScreenDefinition screen, string exitId, string fromScreen, string fromExit)
    {
        foreach (var exit in screen.Exits)
            if (exit.Id == exitId) return exit;
        throw new InvalidOperationException(
            $"Segment exit {fromScreen}:{fromExit} leads to {screen.Layout.Name}:{exitId}, which does not exist.");
    }

    private static void CheckOverlap(List<string> order, Dictionary<string, ScreenDefinition> byId,
        Dictionary<string, PF2eVec> offsets)
    {
        var owner = new Dictionary<(int, int), string>();
        foreach (var id in order)
            foreach (var (x, y) in Painted(byId[id]))
            {
                var global = (offsets[id].x + x, offsets[id].y + y);
                if (owner.TryGetValue(global, out var other))
                    throw new InvalidOperationException(
                        $"Segment screens '{other}' and '{id}' overlap at global tile ({global.Item1}, {global.Item2}).");
                owner[global] = id;
            }
    }

    private static (MapLayout, PF2eVec) Merge(List<string> order, Dictionary<string, ScreenDefinition> byId,
        Dictionary<string, PF2eVec> offsets, Dictionary<string, TileRect> rooms, ScreenDefinition start)
    {
        int minX = rooms.Values.Min(r => r.X), minY = rooms.Values.Min(r => r.Y);
        int maxX = rooms.Values.Max(r => r.X + r.Width), maxY = rooms.Values.Max(r => r.Y + r.Height);
        var layout = new MapLayout
        {
            Name = start.Layout.Name,
            Seed = start.Seed,
            DeploymentZones = Array.Empty<DeploymentZoneData>(),
        };
        layout.Initialize(maxX - minX, maxY - minY);

        foreach (var id in order)
        {
            var source = byId[id].Layout;
            int dx = offsets[id].x - minX, dy = offsets[id].y - minY;
            foreach (var (x, y) in Painted(byId[id]))
            {
                int mx = x + dx, my = y + dy;
                layout.SetTile(mx, my, source.GetTile(x, y));
                layout.SetSurface(mx, my, source.GetSurface(x, y));
                layout.SetTerrainDifficulty(mx, my, source.GetTerrainDifficulty(x, y));
                layout.SetElevation(mx, my, source.GetElevation(x, y));
                layout.SetCornerHeights(mx, my, source.GetCornerHeights(x, y));
                layout.SetFeatures(mx, my, source.GetFeatures(x, y));
                layout.SetFeatureLabel(mx, my, source.GetFeatureLabel(x, y));
            }
        }
        return (layout, new PF2eVec(minX, minY));
    }

    private static IEnumerable<(int X, int Y)> Painted(ScreenDefinition screen)
    {
        for (int y = 0; y < screen.Height; y++)
            for (int x = 0; x < screen.Width; x++)
                if (screen.Layout.GetTile(x, y) != TileRole.Empty) yield return (x, y);
    }

    private static TileRect Rect(ScreenDefinition screen, PF2eVec offset) =>
        new(offset.x, offset.y, screen.Width, screen.Height);

    private static PF2eVec Add(PF2eVec a, PF2eVec b) => new(a.x + b.x, a.y + b.y);

    private static PF2eVec Sub(PF2eVec a, PF2eVec b) => new(a.x - b.x, a.y - b.y);
}
