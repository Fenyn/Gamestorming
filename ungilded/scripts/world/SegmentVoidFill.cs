using System;
using System.Collections.Generic;
using PF2e.Grid;
using PF2e.MapGen;

namespace Ungilded.World;

/// <summary>
/// The render copy of a merged segment layout: every Empty tile inside the bounds becomes wall, so
/// the gaps between rooms draw as solid rock instead of a canyon. Each filled tile copies the
/// surface and top of the nearest painted wall, so the fill carries each room's own wall top outward
/// and never stands taller than the walls it meets. The gameplay layout keeps its Empty tiles. The
/// cutaway takes every field wall, fill included, down to its stub at most, never away.
/// </summary>
public static class SegmentVoidFill
{
    private static readonly (int X, int Y)[] Steps = { (1, 0), (-1, 0), (0, 1), (0, -1) };

    public static MapLayout Fill(MapLayout merged)
    {
        var copy = Copy(merged);
        var queue = new Queue<(int X, int Y, int From)>();
        for (int y = 0; y < merged.Height; y++)
            for (int x = 0; x < merged.Width; x++)
                if (merged.GetTile(x, y) == TileRole.Wall) queue.Enqueue((x, y, y * merged.Width + x));

        while (queue.Count > 0)
        {
            var (x, y, from) = queue.Dequeue();
            foreach (var (dx, dy) in Steps)
            {
                int nx = x + dx, ny = y + dy;
                if (!copy.IsInBounds(nx, ny) || copy.GetTile(nx, ny) != TileRole.Empty) continue;
                int fx = from % merged.Width, fy = from / merged.Width;
                var top = merged.GetCornerHeights(fx, fy).MaxHeight;
                copy.SetTile(nx, ny, TileRole.Wall);
                copy.SetSurface(nx, ny, merged.GetSurface(fx, fy));
                copy.SetTerrainDifficulty(nx, ny, TerrainDifficulty.Normal);
                copy.SetElevation(nx, ny, merged.GetElevation(fx, fy));
                copy.SetCornerHeights(nx, ny, TileCornerHeights.Flat(top));
                queue.Enqueue((nx, ny, from));
            }
        }
        return copy;
    }

    private static MapLayout Copy(MapLayout source)
    {
        var copy = new MapLayout
        {
            Name = source.Name,
            Seed = source.Seed,
            DeploymentZones = Array.Empty<DeploymentZoneData>(),
        };
        copy.Initialize(source.Width, source.Height);
        for (int y = 0; y < source.Height; y++)
            for (int x = 0; x < source.Width; x++)
            {
                copy.SetTile(x, y, source.GetTile(x, y));
                copy.SetSurface(x, y, source.GetSurface(x, y));
                copy.SetTerrainDifficulty(x, y, source.GetTerrainDifficulty(x, y));
                copy.SetElevation(x, y, source.GetElevation(x, y));
                copy.SetCornerHeights(x, y, source.GetCornerHeights(x, y));
                copy.SetFeatures(x, y, source.GetFeatures(x, y));
                copy.SetFeatureLabel(x, y, source.GetFeatureLabel(x, y));
            }
        return copy;
    }
}
