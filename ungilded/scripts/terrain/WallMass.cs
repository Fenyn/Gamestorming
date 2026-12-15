using System;
using System.Collections.Generic;
using PF2e.MapGen;
using Ungilded.Data;

namespace Ungilded.Terrain;

/// <summary>How one build shades its wall tops by depth in the masonry: the darkening, the tiles it
/// takes to reach it, where the tops start fading to <see cref="Void"/> and over how many tiles.</summary>
internal readonly record struct MassShading(float Darken, float Tiles, float VoidFrom, float VoidSpan, MapColor Void)
{
    /// <summary>The theme's field values on a field with a void colour, else its battle values,
    /// which never fade.</summary>
    public static MassShading For(MapThemeDefinition theme, bool field) =>
        field && theme.VoidColor is { } dark && theme.FieldWallMassDarken > 0f
            ? new MassShading(theme.FieldWallMassDarken, theme.FieldWallMassTiles, theme.FieldMassVoidFrom, theme.FieldMassVoidSpan, dark)
            : new MassShading(theme.WallMassDarken, theme.WallMassTiles, float.PositiveInfinity, 1f, theme.VoidColor ?? default);
}

/// <summary>
/// How deep in solid masonry each tile corner lies: the tile distance (8 neighbours) from the
/// nearest open floor tile, read at each corner as the least of the four tiles around it. A corner
/// on the floor's edge is 0; a corner with no open floor anywhere is <see cref="float.MaxValue"/>.
/// </summary>
internal static class WallMass
{
    public static float[] Corners(MapLayout layout)
    {
        int w = layout.Width, h = layout.Height;
        var depth = new int[w * h];
        var queue = new Queue<(int X, int Y)>();
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                bool open = layout.GetTile(x, y) is not (TileRole.Wall or TileRole.Empty);
                depth[y * w + x] = open ? 0 : int.MaxValue;
                if (open) queue.Enqueue((x, y));
            }
        while (queue.Count > 0)
        {
            var (x, y) = queue.Dequeue();
            int next = depth[y * w + x] + 1;
            for (int dy = -1; dy <= 1; dy++)
                for (int dx = -1; dx <= 1; dx++)
                {
                    int nx = x + dx, ny = y + dy;
                    if (nx < 0 || ny < 0 || nx >= w || ny >= h || depth[ny * w + nx] <= next) continue;
                    depth[ny * w + nx] = next;
                    queue.Enqueue((nx, ny));
                }
        }

        var corners = new float[(w + 1) * (h + 1)];
        for (int cy = 0; cy <= h; cy++)
            for (int cx = 0; cx <= w; cx++)
            {
                int least = int.MaxValue;
                for (int ty = cy - 1; ty <= cy; ty++)
                    for (int tx = cx - 1; tx <= cx; tx++)
                        if (tx >= 0 && ty >= 0 && tx < w && ty < h) least = Math.Min(least, depth[ty * w + tx]);
                corners[cy * (w + 1) + cx] = least == int.MaxValue ? float.MaxValue : least;
            }
        return corners;
    }
}
