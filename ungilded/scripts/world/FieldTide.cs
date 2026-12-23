using System.Collections.Generic;
using Godot;
using PF2e.MapGen;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// The stain old water leaves: a skin over every wall that rises from a basin, from its foot to the
/// high water line. The tide shader reads UV.y as metres below that line and UV.x as metres along it.
/// </summary>
public static class FieldTide
{
    /// <summary>Metres the skin stands off its wall.</summary>
    private const float Gap = 0.012f;

    /// <summary>Metres the stain reaches above the water.</summary>
    private const float Above = 0.07f;

    /// <summary>Mesh in the basin layout's own tiles, heights in metres. Null when no wall rises from it.</summary>
    public static ArrayMesh? Build(MapLayout layout, IReadOnlyCollection<PF2eVec> basin, int high, float scale)
    {
        var tool = new SurfaceTool();
        tool.Begin(Mesh.PrimitiveType.Triangles);
        bool any = false;
        foreach (var tile in basin)
            foreach (var step in FloorPlan.Sides)
            {
                var next = new PF2eVec(tile.x + step.x, tile.y + step.y);
                if (!layout.IsInBounds(next.x, next.y) || layout.GetTile(next.x, next.y) == TileRole.Water) continue;
                var (a, b) = Edge(tile, step);
                float line = high * scale + Above;
                float topA = Mathf.Min(line, CornerAt(layout, next, a) * scale), topB = Mathf.Min(line, CornerAt(layout, next, b) * scale);
                float footA = CornerAt(layout, tile, a) * scale, footB = CornerAt(layout, tile, b) * scale;
                if (topA <= footA && topB <= footB) continue;
                any = true;
                var off = new Vector3(-step.x, 0f, -step.y) * Gap;
                Vector3 At(Vector2I corner, float y) => new Vector3(corner.X, y, corner.Y) + off;
                Quad(tool, -new Vector3(step.x, 0f, step.y), line, At(a, footA), At(b, footB), At(b, Mathf.Max(topB, footB)), At(a, Mathf.Max(topA, footA)));
            }
        return any ? tool.Commit() : null;
    }

    /// <summary>The larger floor difference, corner units, at the two ends of the edge between a tile
    /// and its neighbour.</summary>
    public static int EdgeDrop(MapLayout layout, PF2eVec tile, PF2eVec step)
    {
        var next = new PF2eVec(tile.x + step.x, tile.y + step.y);
        var (a, b) = Edge(tile, step);
        return Mathf.Max(Mathf.Abs(CornerAt(layout, tile, a) - CornerAt(layout, next, a)), Mathf.Abs(CornerAt(layout, tile, b) - CornerAt(layout, next, b)));
    }

    /// <summary>The two grid corners an edge of a tile runs between.</summary>
    private static (Vector2I A, Vector2I B) Edge(PF2eVec tile, PF2eVec step)
    {
        int x = tile.x + (step.x > 0 ? 1 : 0), y = tile.y + (step.y > 0 ? 1 : 0);
        return step.x != 0 ? (new(x, tile.y), new(x, tile.y + 1)) : (new(tile.x, y), new(tile.x + 1, y));
    }

    private static int CornerAt(MapLayout layout, PF2eVec tile, Vector2I corner)
    {
        var c = layout.GetCornerHeights(tile.x, tile.y);
        bool east = corner.X > tile.x, far = corner.Y > tile.y;
        return Mathf.RoundToInt(far ? (east ? c.NE : c.NW) : (east ? c.SE : c.SW));
    }

    private static void Quad(SurfaceTool tool, Vector3 normal, float line, Vector3 a, Vector3 b, Vector3 c, Vector3 d)
    {
        foreach (var v in new[] { a, b, c, a, c, d })
        {
            tool.SetNormal(normal);
            tool.SetUV(new Vector2(v.X + v.Z, line - v.Y));
            tool.AddVertex(v);
        }
    }
}
