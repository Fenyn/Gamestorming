using System;
using System.Collections.Generic;

namespace Ungilded.Terrain;

/// <summary>
/// The walls that face the camera across floor. The cut for floor behind such a wall reaches only part of
/// its length, which would leave it broken off halfway, so each one is cut or left standing whole: the back
/// wall of a room stands, and drops whole should it hide a figure; the side of a passage comes down.
/// </summary>
public sealed partial class CutawayMap
{
    /// <summary>Floor at least this many tiles deep in front of a wall makes it the back wall of a room.</summary>
    private const int RoomDepthTiles = 3;

    /// <summary>Per view, the walls left standing that the cut wanted part of, with what goes when one drops.</summary>
    private List<List<(int X, int Y)>>[] _backWalls = Array.Empty<List<List<(int X, int Y)>>>();

    /// <summary>One wall cut whole can leave another partly cut, so the walls are gone over this often at most.</summary>
    private const int RunPasses = 4;

    /// <summary>The masks before the walls were made whole.</summary>
    private int[] _floorMasks = Array.Empty<int>();

    /// <summary>Whether any view of the quadrant cuts the tile for floor behind it, not only to take the rest of
    /// its wall down with it. A torch keeps its place on a wall this leaves standing.</summary>
    public bool IsCutForFloor(int x, int y, int quadrant)
        => _layout.IsInBounds(x, y) && ((_floorMasks.Length > 0 ? _floorMasks : _masks)[y * Width + x] >> View(quadrant, 0) & AllSlants) != 0;

    private void CutWholeRuns()
    {
        _floorMasks = (int[])_masks.Clone();
        _backWalls = new List<List<(int X, int Y)>>[Views];
        _runs = new List<(List<(int X, int Y)>, (int X, int Y))>[Views];
        for (int view = 0; view < Views; view++)
        {
            _backWalls[view] = new List<List<(int X, int Y)>>();
            _runs[view] = new List<(List<(int X, int Y)>, (int X, int Y))>(FacingRuns(view));
            for (int pass = 0; pass < RunPasses; pass++)
            {
                bool changed = false;
                foreach (var (run, toward) in _runs[view]) changed |= MakeWhole(run, toward, view);
                if (!changed) break;
            }
        }
    }

    /// <summary>The straight walls with floor in view on their camera side, each with the step toward that floor.
    /// Walls the camera looks along are not among them.</summary>
    private IEnumerable<(List<(int X, int Y)> Tiles, (int X, int Y) Toward)> FacingRuns(int view)
    {
        int slant = view % Slants;
        foreach (bool facesX in new[] { true, false })
        {
            if (SideOn(slant, facesX)) continue;
            var toward = facesX ? (X: SideX(view), Y: 0) : (X: 0, Y: SideZ(view));
            int dx = facesX ? 0 : 1, dy = 1 - dx;
            bool Faces(int x, int y) => _layout.IsInBounds(x, y) && _cuttable[y * Width + x]
                && _layout.IsInBounds(x + toward.X, y + toward.Y) && _shown[(y + toward.Y) * Width + x + toward.X];
            for (int y = 0; y < Height; y++)
                for (int x = 0; x < Width; x++)
                {
                    if (!Faces(x, y) || Faces(x - dx, y - dy)) continue;
                    var tiles = new List<(int X, int Y)>();
                    for (int i = 0; Faces(x + dx * i, y + dy * i); i++) tiles.Add((x + dx * i, y + dy * i));
                    yield return (tiles, toward);
                }
        }
    }

    private bool MakeWhole(List<(int X, int Y)> run, (int X, int Y) toward, int view)
    {
        int cut = 0;
        foreach (var (x, y) in run)
            if (IsCutFrom(x, y, view)) cut++;
        if (cut == 0 || cut == run.Count) return false;
        var whole = WholeCut(run, toward, view, NoTiles);
        if (cut * 2 < run.Count && IsBackWall(run, toward))
        {
            foreach (var (x, y) in run) _masks[y * Width + x] &= ~(1 << view);
            _backWalls[view].Add(whole);
            return true;
        }
        // Part of it shelters an alcove and has to stand, so all of it does.
        if (!run.TrueForAll(whole.Contains))
        {
            foreach (var (x, y) in run) _masks[y * Width + x] &= ~(1 << view);
            return true;
        }
        bool changed = false;
        foreach (var (x, y) in whole)
        {
            if (IsCutFrom(x, y, view)) continue;
            _masks[y * Width + x] |= 1 << view;
            changed = true;
        }
        return changed;
    }

    /// <summary>True when most of the wall has a room's depth of open floor in front of it.</summary>
    private bool IsBackWall(List<(int X, int Y)> run, (int X, int Y) toward)
    {
        int deep = 0;
        foreach (var (x, y) in run)
        {
            int depth = 0;
            while (depth < RoomDepthTiles && _layout.IsInBounds(x + toward.X * (depth + 1), y + toward.Y * (depth + 1))
                && Open(_layout, x + toward.X * (depth + 1), y + toward.Y * (depth + 1))) depth++;
            if (depth == RoomDepthTiles) deep++;
        }
        return deep * 2 > run.Count;
    }

    /// <summary>The wall with the masonry behind it that is cut or has to be: each standing tile takes the depth
    /// of the nearest cut one, so the opening keeps straight sides. With
    /// no figure's <paramref name="down"/> it stops at a wall that shelters an alcove.</summary>
    private List<(int X, int Y)> WholeCut(List<(int X, int Y)> run, (int X, int Y) toward, int view, HashSet<(int X, int Y)> down)
    {
        var tiles = new List<(int X, int Y)>();
        for (int i = 0; i < run.Count; i++)
        {
            int depth = 0;
            for (int off = 0; off < run.Count && depth == 0; off++)
                foreach (int j in new[] { i - off, i + off })
                    if (j >= 0 && j < run.Count) depth = Math.Max(depth, CutDepth(run[j], toward, view, down));
            for (int k = 0; k < depth; k++)
            {
                int x = run[i].X - toward.X * k, y = run[i].Y - toward.Y * k;
                if (!_layout.IsInBounds(x, y) || !_cuttable[y * Width + x] || Pinned(x, y, 1 << QuadrantOf(view))
                    || (down.Count == 0 && SheltersBay(x, y, SideX(view), SideZ(view), -1))) break;
                tiles.Add((x, y));
            }
        }
        return tiles;
    }

    /// <summary>How many tiles are cut, or in <paramref name="down"/>, in a row from <paramref name="tile"/>
    /// away from the camera.</summary>
    private int CutDepth((int X, int Y) tile, (int X, int Y) toward, int view, HashSet<(int X, int Y)> down)
    {
        int depth = 0;
        while (Down(tile.X - toward.X * depth, tile.Y - toward.Y * depth)) depth++;
        return depth;

        bool Down(int x, int y) => IsCutFrom(x, y, view) || down.Contains((x, y));
    }

    private static readonly HashSet<(int X, int Y)> NoTiles = new();

    /// <summary>Per view, <see cref="FacingRuns"/>.</summary>
    private List<(List<(int X, int Y)> Tiles, (int X, int Y) Toward)>[] _runs = Array.Empty<List<(List<(int X, int Y)>, (int X, int Y))>>();

    /// <summary>Add to <paramref name="down"/>, the tiles reveals take down in <paramref name="view"/>, the rest of
    /// each wall they would leave partly standing, also where that opens an alcove beside the figure.</summary>
    private void AddWholeRuns(HashSet<(int X, int Y)> down, int view)
    {
        foreach (var (run, toward) in _runs[view])
        {
            if (!run.Exists(down.Contains) || run.TrueForAll(t => down.Contains(t) || IsCutFrom(t.X, t.Y, view))) continue;
            down.UnionWith(WholeCut(run, toward, view, down));
        }
    }

    /// <summary>The walls <paramref name="view"/> leaves partly standing. A corner tile that ends another
    /// standing wall does not count.</summary>
    public IEnumerable<(int X, int Y)> BrokenRuns(int view)
    {
        if (!LimitedDepth) yield break;
        foreach (var (run, _) in _runs[view])
        {
            var standing = run.FindAll(t => !IsCutFrom(t.X, t.Y, view));
            if (standing.Count == 0 || standing.Count == run.Count) continue;
            if (standing.Count == 1 && _runs[view].Exists(other => other.Tiles != run && other.Tiles.Contains(standing[0])
                    && other.Tiles.TrueForAll(t => !IsCutFrom(t.X, t.Y, view)))) continue;
            yield return run[0];
        }
    }
}
