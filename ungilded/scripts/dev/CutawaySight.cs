using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using PF2e.MapGen;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// Which units the drawn terrain hides from a camera position: a straight line from a point above
/// each unit's tile to the camera, tested against the terrain as the cutaway draws it for that
/// camera's quadrant (a cut wall counts at its stub, and so does a pillar with a unit right behind
/// it). Full walls and low walls (pillars) are reported apart.
/// </summary>
public static class CutawaySight
{
    public readonly record struct Blocked(string Unit, PF2eVec Tile, bool ByPillar, bool ByLedge);

    /// <summary>Corner units (1 m) ground stands above a figure before its edge counts as a ledge.</summary>
    private const int LedgeUnits = 8;

    private const float Step = 0.04f;
    private const float Reach = 16f;

    public static List<Blocked> Hidden(SkirtResult skirt, CutawayMap map, float heightScale, TerrainHeightMap boardHeights,
        IEnumerable<ICharacter> units, Vector3 camera, int quadrant, float pointHeight, int wallHeightUnits) =>
        Hidden(skirt, map, heightScale, boardHeights,
            units.Where(u => u.Health is not { IsDead: true }).Select(u => (u.Name, u.GridPosition)),
            camera, quadrant, pointHeight, wallHeightUnits);

    /// <summary>The same check for named figures standing on board tiles (halo tiles included).</summary>
    public static List<Blocked> Hidden(SkirtResult skirt, CutawayMap map, float heightScale, TerrainHeightMap boardHeights,
        IEnumerable<(string Name, PF2eVec Tile)> figures, Vector3 camera, int quadrant, float pointHeight, int wallHeightUnits)
    {
        var hidden = new List<Blocked>();
        var standing = figures.ToList();
        var open = map.PillarsInFront(standing.Select(f => (f.Tile.x + skirt.Margin, f.Tile.y + skirt.Margin)), quadrant);
        foreach (var (name, tile) in standing)
        {
            var from = new Vector3(tile.x + 0.5f, boardHeights.CenterY(tile) + pointHeight, tile.y + 0.5f);
            if (Blocker(skirt, map, open, heightScale, from, camera, tile, quadrant, wallHeightUnits) is { } by)
                hidden.Add(new Blocked(name, tile, by.Pillar, by.Ledge));
        }
        return hidden;
    }

    /// <summary>Null when the line is clear; else whether the first blocker is a low wall. A line only
    /// cut stubs on a ledge block reports the ledge: the higher ground they stand on hides as much.</summary>
    private static (bool Pillar, bool Ledge)? Blocker(SkirtResult skirt, CutawayMap map, HashSet<(int X, int Y)> openPillars, float heightScale,
        Vector3 from, Vector3 camera, PF2eVec own, int quadrant, int wallHeightUnits)
    {
        var layout = skirt.Layout;
        int margin = skirt.Margin;
        var direction = (camera - from).Normalized();
        var flat = new Vector2(direction.X, direction.Z).Length();
        int view = CutawayMap.View(quadrant, CutawayMap.Slant(Mathf.RadToDeg(Mathf.Atan2(Mathf.Abs(direction.X), Mathf.Abs(direction.Z)))));
        int floor = layout.GetCornerHeights(own.x + margin, own.y + margin).MaxHeight;
        (bool Pillar, bool Ledge)? found = null;
        for (float t = Step; t * flat < Reach; t += Step)
        {
            var p = from + direction * t;
            int sx = Mathf.FloorToInt(p.X) + margin, sy = Mathf.FloorToInt(p.Z) + margin;
            if (!layout.IsInBounds(sx, sy)) return found;
            if (sx - margin == own.x && sy - margin == own.y) continue;
            if (layout.GetTile(sx, sy) != TileRole.Wall) continue;
            bool cut = map.IsCutFrom(sx, sy, view) || openPillars.Contains((sx, sy));
            int top = cut ? map.StubTop(sx, sy) : layout.GetCornerHeights(sx, sy).MaxHeight;
            if (p.Y >= top * heightScale) continue;
            if (!cut || !OnLedge(layout, sx, sy, top, floor)) return (map.IsPillar(sx, sy), false);
            found = (false, true);
        }
        return found;
    }

    /// <summary>Ground or water within <see cref="LedgeUnits"/> under the wall's stub, and <see cref="LedgeUnits"/>
    /// or more above <paramref name="floor"/>, touches wall tile (x, y).</summary>
    private static bool OnLedge(MapLayout layout, int x, int y, int stub, int floor)
    {
        for (int oy = -1; oy <= 1; oy++)
            for (int ox = -1; ox <= 1; ox++)
                if (layout.IsInBounds(x + ox, y + oy) && layout.GetTile(x + ox, y + oy) is not (TileRole.Wall or TileRole.Empty)
                    && layout.GetCornerHeights(x + ox, y + oy).MaxHeight is var ground && stub - ground is >= 0 and <= LedgeUnits && ground - floor >= LedgeUnits)
                    return true;
        return false;
    }
}
