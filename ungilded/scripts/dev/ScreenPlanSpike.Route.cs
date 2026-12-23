using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// Story spots that cannot be walked round. The route runs from the field's start exit to the
/// screen farthest from it through the links (seams, jumps, climbs). On every screen of that route,
/// each Cross or Enter spot must cut the floor between the exit the route enters by and the exit it
/// leaves by: a flood fill from the entry over walkable floor that avoids the spot's tiles must not
/// reach the way on.
/// </summary>
public partial class ScreenPlanSpike
{
    private void CheckRouteCuts(WorldPlan world, string startScreen, string startExit)
    {
        var route = Route(world, startScreen, startExit);
        GD.Print($"  [info] route: {string.Join(" -> ", route.Select(r => $"{r.Screen} ({r.Entry}..{r.Next ?? "end"})"))}");
        foreach (var (screen, entry, next) in route)
        {
            if (next == null) continue;
            var def = world.PlanOf(screen).Screens[screen];
            var from = def.Exits.First(e => e.Id == entry).Tile;
            var to = def.Exits.First(e => e.Id == next).Tile;
            Check($"{screen}: floor joins {entry} to {next}", Reaches(def.Layout, from, to, default));
            foreach (var spot in def.Spots.Where(s => s.Kind is StorySpotKind.Cross or StorySpotKind.Enter))
            {
                bool bypass = Reaches(def.Layout, from, to, spot);
                Check($"{screen} spot {spot.Id} ({spot.Kind}) cuts the way from {entry} to {next}", !bypass);
            }
        }
    }

    /// <summary>The screens from the start to the screen farthest from it, each with the exit the
    /// route enters by and the exit it leaves by (null on the last).</summary>
    private static List<(string Screen, string Entry, string? Next)> Route(WorldPlan world, string startScreen, string startExit)
    {
        var links = world.Floors.Values.SelectMany(p => p.Links)
            .Where(l => l.Kind is SegmentLinkKind.Seam or SegmentLinkKind.Jump or SegmentLinkKind.Climb).ToList();
        var parent = new Dictionary<string, SegmentLink?> { [startScreen] = null };
        var order = new List<string> { startScreen };
        for (int i = 0; i < order.Count; i++)
            foreach (var link in links.Where(l => l.FromScreen == order[i] && !parent.ContainsKey(l.ToScreen)))
            {
                parent[link.ToScreen] = link;
                order.Add(link.ToScreen);
            }

        var path = new List<SegmentLink>();
        for (var at = order[^1]; parent[at] is { } link; at = link.FromScreen) path.Insert(0, link);

        var route = new List<(string, string, string?)>();
        string entry = startExit;
        string screen = startScreen;
        foreach (var link in path)
        {
            route.Add((screen, entry, link.FromExit));
            screen = link.ToScreen;
            entry = link.ToExit;
        }
        route.Add((screen, entry, null));
        return route;
    }

    /// <summary>True when walkable floor joins <paramref name="from"/> to <paramref name="to"/>
    /// without crossing <paramref name="spot"/>'s tiles or a drop.</summary>
    private static bool Reaches(MapLayout layout, PF2eVec from, PF2eVec to, ScreenSpotData spot)
    {
        bool InSpot(PF2eVec t) => t.x >= spot.Tile.x && t.y >= spot.Tile.y
            && t.x < spot.Tile.x + spot.Size.x && t.y < spot.Tile.y + spot.Size.y;
        bool Walkable(PF2eVec t) => layout.GetTile(t.x, t.y) is TileRole.Ground or TileRole.Bridge or TileRole.DifficultTerrain;

        if (InSpot(from)) return false;
        var seen = new HashSet<PF2eVec> { from };
        var queue = new Queue<PF2eVec>();
        queue.Enqueue(from);
        while (queue.Count > 0)
        {
            var at = queue.Dequeue();
            if (at == to) return true;
            foreach (var step in FloorPlan.Sides)
            {
                var next = new PF2eVec(at.x + step.x, at.y + step.y);
                if (InSpot(next) || !Walkable(next) || FieldTide.EdgeDrop(layout, at, step) > 1 || !seen.Add(next)) continue;
                queue.Enqueue(next);
            }
        }
        return false;
    }
}
