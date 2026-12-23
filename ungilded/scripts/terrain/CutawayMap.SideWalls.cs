using System;
using System.Collections.Generic;

namespace Ungilded.Terrain;

/// <summary>
/// The walls a camera looks along. They stand, since they hide almost nothing from there. Should one
/// hide a figure after all, it drops whole: the tiles the next slant would cut, joined side to side. The
/// back walls left standing (CutawayMap.Runs.cs) drop whole the same way.
/// </summary>
public sealed partial class CutawayMap
{
    /// <summary>Per view, the tiles of each such wall.</summary>
    private List<List<(int X, int Y)>>[] _sideWalls = Array.Empty<List<List<(int X, int Y)>>>();

    /// <summary>Per view, the wall each tile belongs to; -1 for none.</summary>
    private int[][] _sideWallOf = Array.Empty<int[]>();

    private int SideWallOf(int tile, int view) => _sideWallOf[view].Length == 0 ? -1 : _sideWallOf[view][tile];

    /// <summary>Wall tile (x, y) belongs to a wall that stands in <paramref name="view"/> and drops whole.</summary>
    public bool IsSideWall(int x, int y, int view) => SideWallOf(y * Width + x, view) >= 0;

    /// <summary><paramref name="tiles"/>, which a reveal takes down in <paramref name="view"/>, with every
    /// such wall they are part of or touch: the rest of it would stand as a broken-off block.</summary>
    private HashSet<(int X, int Y)> WithSideWalls(IReadOnlyCollection<(int X, int Y)> tiles, int view)
    {
        var all = new HashSet<(int X, int Y)>(tiles);
        if (_sideWallOf[view].Length == 0) return all;
        foreach (var (x, y) in tiles)
            foreach (var (nx, ny) in new[] { (x, y), (x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1) })
                if (_layout.IsInBounds(nx, ny) && SideWallOf(ny * Width + nx, view) is >= 0 and var wall) all.UnionWith(_sideWalls[view][wall]);
        return all;
    }

    private void FindSideWalls()
    {
        _sideWalls = new List<List<(int X, int Y)>>[Views];
        _sideWallOf = new int[Views][];
        for (int view = 0; view < Views; view++)
        {
            var walls = _sideWalls[view] = new List<List<(int X, int Y)>>();
            int slant = view % Slants;
            bool sideOn = slant is 0 or Slants - 1;
            var of = _sideWallOf[view] = LimitedDepth && (sideOn || _backWalls[view].Count > 0) ? new int[Width * Height] : Array.Empty<int>();
            if (of.Length == 0) continue;
            Array.Fill(of, -1);
            foreach (var wall in _backWalls[view])
            {
                foreach (var (x, y) in wall)
                    if (!IsCutFrom(x, y, view) && of[y * Width + x] < 0) of[y * Width + x] = walls.Count;
                walls.Add(wall);
            }
            if (!sideOn) continue;
            int next = slant == 0 ? view + 1 : view - 1;
            for (int y = 0; y < Height; y++)
                for (int x = 0; x < Width; x++)
                    if (Stands(x, y)) walls.Add(Join(x, y, walls.Count));

            bool Stands(int x, int y) => _layout.IsInBounds(x, y) && of[y * Width + x] < 0 && IsCutFrom(x, y, next) && !IsCutFrom(x, y, view);

            List<(int X, int Y)> Join(int x, int y, int wall)
            {
                var tiles = new List<(int X, int Y)> { (x, y) };
                of[y * Width + x] = wall;
                for (int i = 0; i < tiles.Count; i++)
                    foreach (var (dx, dy) in Directions)
                    {
                        var (nx, ny) = (tiles[i].X + dx, tiles[i].Y + dy);
                        if (!Stands(nx, ny)) continue;
                        of[ny * Width + nx] = wall;
                        tiles.Add((nx, ny));
                    }
                return tiles;
            }
        }
    }
}
