using System;
using System.Linq;
using PF2e.MapGen;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>Makes a road broad where it runs off the edge of an open map, so the way out reads as one from afar.</summary>
public static class RoadEnds
{
    /// <summary>Tiles in from the edge that are broad, and tiles to either side of the road's middle.</summary>
    private const int Length = 8, Side = 1;

    /// <summary>Tiles the road may step aside from one row to the next.</summary>
    private const int Bend = 2;

    public static void Widen(ScreenDefinition map)
    {
        if (!OpenAir.Is(map.BiomeId)) return;
        foreach (var exit in map.Exits)
            if (!exit.LeavesField && !exit.Doorway && SegmentLayout.EdgeStep(map, exit.Tile) is { } step) Widen(map.Layout, exit.Tile, step);
    }

    private static void Widen(MapLayout map, PF2eVec edge, PF2eVec step)
    {
        var across = new PF2eVec(Math.Abs(step.y), Math.Abs(step.x));
        int middle = 0;
        for (int d = 0; d < Length; d++)
        {
            var run = Enumerable.Range(middle - Bend, 2 * Bend + 1).Where(a => IsRoad(map, At(d, a))).ToList();
            if (run.Count > 0) middle = (int)Math.Round(run.Average(), MidpointRounding.AwayFromZero);
            else if (d > 0) return;
            for (int a = middle - Side; a <= middle + Side; a++)
                if (map.GetTile(At(d, a).x, At(d, a).y) == TileRole.Ground && map.GetSurface(At(d, a).x, At(d, a).y) == SurfaceType.Grass)
                    map.SetSurface(At(d, a).x, At(d, a).y, SurfaceType.Dirt);
        }

        PF2eVec At(int d, int a) => new(edge.x - step.x * d + across.x * a, edge.y - step.y * d + across.y * a);
    }

    private static bool IsRoad(MapLayout map, PF2eVec at) => map.IsInBounds(at.x, at.y) && map.GetSurface(at.x, at.y) is SurfaceType.Dirt or SurfaceType.Stone;
}
