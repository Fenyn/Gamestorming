using Godot;
using PF2e.Grid;
using PF2e.MapGen;

namespace Ungilded.Terrain;

/// <summary>
/// The water of a walked field with <see cref="TerrainMeshOptions.SlopedShores"/>: its surface over each water tile and the
/// tiles round it, and the bed under it. The bed carries the bank's slope on, so no tile edge shows through the water.
/// </summary>
internal static class ShorePass
{
    /// <summary>Corner units the bed lies under the surface where no land touches it.</summary>
    private const int BedDepthUnits = 6;

    /// <summary>Give the bed, and the grass whose corner dips under the water, the bank's bare ground.</summary>
    internal static void PaintBed(MapLayout layout, SurfaceType[] surfaces)
    {
        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++)
            {
                ref var surface = ref surfaces[y * layout.Width + x];
                if (surface == SurfaceType.Water || surface == SurfaceType.Grass && WaterAt(layout, x, y) != null) surface = SurfaceType.Dirt;
            }
    }

    /// <summary>Corner height of the water on (x, y) or in one of the eight tiles round it, or null.</summary>
    internal static int? WaterAt(MapLayout layout, int x, int y)
    {
        for (int ny = y - 1; ny <= y + 1; ny++)
            for (int nx = x - 1; nx <= x + 1; nx++)
                if (IsWater(layout, nx, ny)) return layout.GetCornerHeights(nx, ny).MaxHeight;
        return null;
    }

    internal static void Render(TerrainBuildContext ctx, int x, int y, TileRole role, int water, Vector3 vSW, Vector3 vSE, Vector3 vNE, Vector3 vNW)
    {
        var layout = ctx.Layout;
        float level = water * ctx.HeightScale;
        TerrainGeometry.AddQuad(ctx.Palette.Top(SurfaceType.Water), role == TileRole.Water ? ctx.Collision : null,
            vSW with { Y = level }, vSE with { Y = level }, vNE with { Y = level }, vNW with { Y = level });
        if (role != TileRole.Water) return;
        TerrainGeometry.AddQuad(ctx.Palette.Top(SurfaceType.Dirt), null,
            vSW with { Y = Bed(x, y) }, vSE with { Y = Bed(x + 1, y) }, vNE with { Y = Bed(x + 1, y + 1) }, vNW with { Y = Bed(x, y + 1) });

        float Bed(int cx, int cy) => (LandAt(layout, cx, cy) ?? water - BedDepthUnits) * ctx.HeightScale;
    }

    /// <summary>Height the ground takes at corner (cx, cy), or null where water and bridges lie all round it.</summary>
    private static int? LandAt(MapLayout layout, int cx, int cy)
    {
        for (int y = cy - 1; y <= cy; y++)
            for (int x = cx - 1; x <= cx; x++)
            {
                if (!layout.IsInBounds(x, y) || layout.GetTile(x, y) is TileRole.Water or TileRole.Bridge or TileRole.Empty) continue;
                var at = layout.GetCornerHeights(x, y);
                // Corners name +Z as north.
                return (x == cx, y == cy) switch
                {
                    (true, true) => at.SW,
                    (true, false) => at.NW,
                    (false, true) => at.SE,
                    _ => at.NE,
                };
            }
        return null;
    }

    private static bool IsWater(MapLayout layout, int x, int y) => layout.IsInBounds(x, y) && layout.GetTile(x, y) == TileRole.Water;
}
