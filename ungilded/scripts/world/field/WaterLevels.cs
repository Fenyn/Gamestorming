using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

internal static class WaterLevels
{
    internal static bool IsOpen(MapLayout layout, PF2eVec tile) =>
        layout.GetTile(tile.x, tile.y) is TileRole.Ground or TileRole.Bridge or TileRole.DifficultTerrain or TileRole.Water;

    internal static int Low(MapLayout layout, PF2eVec tile)
    {
        var c = layout.GetCornerHeights(tile.x, tile.y);
        return Mathf.RoundToInt(Mathf.Min(Mathf.Min(c.NW, c.NE), Mathf.Min(c.SW, c.SE)));
    }

    /// <summary>The highest channel surface of a screen, corner units, or null without a channel.</summary>
    internal static int? HighWater(MapLayout layout) =>
        Tiles(layout).Where(t => layout.GetTile(t.x, t.y) == TileRole.Water).Select(t => (int?)Low(layout, t)).Max();

    private static IEnumerable<PF2eVec> Tiles(MapLayout layout) =>
        from y in Enumerable.Range(0, layout.Height) from x in Enumerable.Range(0, layout.Width) select new PF2eVec(x, y);

    /// <summary>The basin of a gated climb: the open tiles joined to it that lie below the screen's
    /// high water. Empty when the climb stands on dry level floor.</summary>
    public static HashSet<PF2eVec> Basin(MapLayout layout, PF2eVec climb)
    {
        var basin = new HashSet<PF2eVec>();
        if (HighWater(layout) is not { } high || Low(layout, climb) >= high) return basin;
        var queue = new Queue<PF2eVec>(new[] { climb });
        basin.Add(climb);
        while (queue.Count > 0)
        {
            var at = queue.Dequeue();
            foreach (var step in FloorPlan.Sides)
            {
                var next = new PF2eVec(at.x + step.x, at.y + step.y);
                if (layout.IsInBounds(next.x, next.y) && IsOpen(layout, next) && Low(layout, next) < high && basin.Add(next))
                    queue.Enqueue(next);
            }
        }
        return basin;
    }

    internal static List<PF2eVec> LowChannel(MapLayout layout, int high) =>
        Tiles(layout).Where(t => layout.GetTile(t.x, t.y) == TileRole.Water && Low(layout, t) < high).ToList();
}
