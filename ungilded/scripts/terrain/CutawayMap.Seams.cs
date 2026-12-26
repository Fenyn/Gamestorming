using System;
using System.Collections.Generic;
using PF2e.Grid;
using PF2e.MapGen;

namespace Ungilded.Terrain;

/// <summary>The faces and surfaces a <see cref="CutawayMap"/> adds to the drawn terrain: masonry end
/// faces where a cut wall meets a standing one, and the lowered copy of the layout a pick ray hits.</summary>
public sealed partial class CutawayMap
{
    /// <summary>A masonry face on the edge of wall tile (<paramref name="X"/>, <paramref name="Y"/>)
    /// toward its neighbour <paramref name="Toward"/>, from corner height <paramref name="Top"/> down
    /// to <paramref name="Bottom"/>. Hidden inside solid masonry; shown where the neighbour is cut and
    /// this tile stands.</summary>
    public readonly record struct Seam(int X, int Y, CardinalDirection Toward, int Top, int Bottom);

    private readonly List<Seam> _seams = new();

    /// <summary>The end faces between neighbouring walls whose cut can differ, both ways round: by
    /// the static rule, or because a reveal can take one of them down while the other stands.</summary>
    public IReadOnlyList<Seam> Seams => _seams;

    private void FindSeams(MapLayout layout, int wallHeightUnits)
    {
        for (int y = 0; y < Height; y++)
            for (int x = 0; x < Width; x++)
            {
                if (layout.GetTile(x, y) != TileRole.Wall) continue;
                foreach (var dir in new[] { CardinalDirection.North, CardinalDirection.East, CardinalDirection.South, CardinalDirection.West })
                {
                    var (nx, ny) = dir switch
                    {
                        CardinalDirection.North => (x, y + 1),
                        CardinalDirection.South => (x, y - 1),
                        CardinalDirection.East => (x + 1, y),
                        _ => (x - 1, y),
                    };
                    if (!layout.IsInBounds(nx, ny) || layout.GetTile(nx, ny) != TileRole.Wall) continue;
                    int i = y * Width + x, n = ny * Width + nx;
                    if (_masks[i] == _masks[n] && _deep[i] == _deep[n] && !CanReveal(x, y) && !CanReveal(nx, ny)) continue;
                    int top = Math.Min(layout.GetCornerHeights(x, y).MaxHeight, layout.GetCornerHeights(nx, ny).MaxHeight);
                    int foot = Foot(layout, x, y, wallHeightUnits);
                    // Between two tiles that both drop away, a face below the higher foot would stay behind as a loose strip.
                    int bottom = _deep[i] && _deep[n] ? foot : Math.Min(foot, Foot(layout, nx, ny, wallHeightUnits));
                    if (top > bottom) _seams.Add(new Seam(x, y, dir, top, bottom));
                }
            }
    }

    /// <summary>The floor a wall stands on: its stub's foot when it can be cut, else the floor
    /// beside it, else its top less the wall height.</summary>
    private int Foot(MapLayout layout, int x, int y, int wallHeightUnits)
    {
        int i = y * Width + x;
        if (_masks[i] != 0 || _cuttable[i]) return _stubTops[i] - (_deep[i] ? 0 : StubUnits);
        return LowestOpenBeside(layout, x, y) ?? layout.GetCornerHeights(x, y).MaxHeight - wallHeightUnits;
    }

    /// <summary>A copy of <paramref name="layout"/> with every tile the camera can cut lowered to
    /// its stub: the surface a pick ray should hit.</summary>
    public MapLayout PickLayout(MapLayout layout)
    {
        var copy = new MapLayout { Name = layout.Name + "_pick", Seed = layout.Seed, BorderWidth = layout.BorderWidth };
        copy.Initialize(layout.Width, layout.Height);
        Array.Copy(layout.Tiles, copy.Tiles, layout.Tiles.Length);
        Array.Copy(layout.Surfaces, copy.Surfaces, layout.Surfaces.Length);
        Array.Copy(layout.Elevations, copy.Elevations, layout.Elevations.Length);
        Array.Copy(layout.CornerHeights, copy.CornerHeights, layout.CornerHeights.Length);
        Array.Copy(layout.TerrainDifficulties, copy.TerrainDifficulties, layout.TerrainDifficulties.Length);
        for (int y = 0; y < Height; y++)
            for (int x = 0; x < Width; x++)
                if (Mask(x, y) != 0)
                    copy.SetCornerHeights(x, y, TileCornerHeights.Flat(StubTop(x, y)));
        return copy;
    }
}
