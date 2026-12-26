using System;
using System.Collections.Generic;
using PF2e.Grid;
using PF2e.MapGen;
using Ungilded.Content;

namespace Ungilded.Terrain;

/// <summary>
/// The land round a walked map in the open, in place of the halo <see cref="SkirtLayout"/> makes for a battle board: deep
/// woods that rise to a hill at the rim, and through a gap at each road the tiles of the map it leads to, full size and in
/// place. All of it is one layout, so the ground, trees and light on both sides of a join are the same. The copied tiles
/// keep their walls and water as painted, for <see cref="TreeWalls"/> to turn into trees and drawn water with the board's own.
/// </summary>
internal sealed class FieldSkirt
{
    /// <summary>Tiles of land on every side. The camera looks down 24 degrees or more from 44 m at most.</summary>
    public const int Margin = 28;

    /// <summary>Tiles over which a neighbour's ground eases from the board's edge to its own height.</summary>
    private const float BlendTiles = 10f;

    /// <summary>Share of the woods' tiles with a tree, at the board's edge and from <see cref="DeepRing"/> on.</summary>
    private const float TreesNear = 0.08f, TreesDeep = 0.2f, DeepRing = 8f;
    private const int TreesFrom = 2;

    /// <summary>Tiles from a road, and from water, that hold no tree.</summary>
    private const int ClearOfRoad = 2, ClearOfWater = 1;

    /// <summary>Tiles to either side of a neighbour's road that hold no tree, and how far out.</summary>
    private const int GateAside = 3, GateAhead = 10;

    /// <summary>Rings at the rim whose trees stand close and close every gap, and the share of tiles with one.</summary>
    private const int ClosedRings = 4;
    private const float TreesAtRim = 0.32f;

    /// <summary>Tiles a stream runs straight before it may step aside by one.</summary>
    private const int StreamReach = 4;

    /// <summary>Corner units a bank lies under the water beside it.</summary>
    private const int BankUnits = 1;

    private const int TreeSalt = 0x5B17, StreamSalt = 0x71A3;

    private enum Land : byte { Board, Woods, Road, Stream, Neighbour }

    private readonly MapLayout _board, _skirt;
    private readonly IReadOnlyList<NeighbourMap> _neighbours;
    private readonly int _wallHeight, _w, _h;
    private readonly Land[] _land;
    private readonly int[] _from;
    private readonly SkirtRelief _relief;

    /// <param name="wallHeight">Corner units a wall tile rises above the ground under it.</param>
    public static SkirtResult Build(MapLayout board, IReadOnlyList<NeighbourMap> neighbours, int wallHeight) =>
        new FieldSkirt(board, neighbours, wallHeight).Build();

    private FieldSkirt(MapLayout board, IReadOnlyList<NeighbourMap> neighbours, int wallHeight)
    {
        (_board, _neighbours, _wallHeight) = (board, neighbours, wallHeight);
        _skirt = new MapLayout { Name = board.Name + "_skirt", Seed = board.Seed, BorderWidth = board.BorderWidth + Margin, Snowfall = board.Snowfall };
        (_w, _h) = (board.Width + 2 * Margin, board.Height + 2 * Margin);
        _skirt.Initialize(_w, _h);
        _land = new Land[_w * _h];
        _from = new int[_w * _h];
        _relief = new SkirtRelief(_w, _h);
    }

    private SkirtResult Build()
    {
        SkirtLayout.CopyBoard(_board, _skirt, Margin);
        ShareOut();
        LeadOut();
        CopyNeighbours();
        PinGround();
        _relief.Solve((x, y) => SkirtLayout.VertexRing(x, y, Margin, _board), Margin, _board.Seed);
        var trees = new List<(int X, int Y)>();
        for (int y = 0; y < _h; y++)
            for (int x = 0; x < _w; x++)
            {
                if (LandAt(x, y) is not (Land.Woods or Land.Road)) continue;
                // Corners name +Z as north.
                Stand(x, y, new TileCornerHeights { NW = _relief.At(x, y + 1), NE = _relief.At(x + 1, y + 1), SE = _relief.At(x + 1, y), SW = _relief.At(x, y) });
                if (LandAt(x, y) == Land.Woods && Grows(x, y)) trees.Add((x, y));
            }
        for (int y = 0; y < _h; y++)
            for (int x = 0; x < _w; x++)
                if (Ring(x, y) > Margin - ClosedRings && _skirt.GetTile(x, y) == TileRole.Ground && !trees.Contains((x, y))
                    && MapHash.Hash01(x, y, _board.Seed + TreeSalt + 1) < TreesAtRim) trees.Add((x, y));
        return new SkirtResult(_skirt, Margin, trees) { OpenLand = true };
    }

    private Land LandAt(int x, int y) => _land[y * _w + x];

    private int Ring(int x, int y) => SkirtLayout.TileRing(x, y, Margin, _board);

    private void ShareOut()
    {
        for (int y = 0; y < _h; y++)
            for (int x = 0; x < _w; x++)
            {
                if (Ring(x, y) == 0) continue;
                _land[y * _w + x] = Land.Woods;
                _skirt.SetTile(x, y, TileRole.Ground);
                _skirt.SetSurface(x, y, SurfaceType.Grass);
                for (int n = 0; n < _neighbours.Count; n++)
                {
                    if (!_neighbours[n].Shows(x - Margin, y - Margin)) continue;
                    _land[y * _w + x] = Land.Neighbour;
                    _from[y * _w + x] = n;
                    break;
                }
            }
    }

    // ─────────────────────────── roads and streams that run off the board ───────────────────────────

    private void LeadOut()
    {
        foreach (var (dx, dy) in new[] { (-1, 0), (1, 0), (0, -1), (0, 1) })
        {
            int length = dx != 0 ? _board.Height : _board.Width;
            for (int at = 0, run; at < length; at += run)
            {
                var kind = Leaves(Edge(dx, dy, at), out _);
                for (run = 1; at + run < length && Leaves(Edge(dx, dy, at + run), out _) == kind; run++) { }
                if (kind != Land.Woods) Lead(dx, dy, at, run, kind);
            }
        }
    }

    private (int X, int Y) Edge(int dx, int dy, int at) =>
        dx != 0 ? (dx > 0 ? _board.Width - 1 : 0, at) : (at, dy > 0 ? _board.Height - 1 : 0);

    /// <summary>What runs off the board at an edge tile: a stream, a road no neighbour takes on, or nothing (woods).</summary>
    private Land Leaves((int X, int Y) tile, out int level)
    {
        var (x, y) = tile;
        level = _board.GetCornerHeights(x, y).MaxHeight;
        if (_board.GetTile(x, y) == TileRole.Water) return Land.Stream;
        if (_board.GetTile(x, y) != TileRole.Ground || _board.GetSurface(x, y) != SurfaceType.Dirt) return Land.Woods;
        foreach (var map in _neighbours)
            if (map.From(x, y) is (0, <= NeighbourMap.GapTiles)) return Land.Woods;
        return Land.Road;
    }

    private void Lead(int dx, int dy, int at, int run, Land kind)
    {
        Leaves(Edge(dx, dy, at), out int level);
        int aside = 0;
        for (int d = 1; d <= Margin; d++)
        {
            if (d % StreamReach == 0) aside += (int)(MapHash.Hash01(at, d, _board.Seed + StreamSalt) * 3f) - 1;
            for (int i = 0; i < run; i++)
            {
                var (ex, ey) = Edge(dx, dy, at);
                int x = Margin + ex + dx * d + (dx != 0 ? 0 : i + aside), y = Margin + ey + dy * d + (dy != 0 ? 0 : i + aside);
                if (x < 0 || y < 0 || x >= _w || y >= _h || LandAt(x, y) is Land.Board or Land.Stream) continue;
                if (LandAt(x, y) == Land.Neighbour && _neighbours[_from[y * _w + x]].From(x - Margin, y - Margin).Aside <= NeighbourMap.GapTiles) continue;
                _land[y * _w + x] = kind;
                if (kind == Land.Road)
                {
                    _skirt.SetSurface(x, y, SurfaceType.Dirt);
                    continue;
                }
                _skirt.SetTile(x, y, TileRole.Water);
                _skirt.SetSurface(x, y, SurfaceType.Water);
                _skirt.SetCornerHeights(x, y, TileCornerHeights.Flat(level));
            }
        }
    }

    // ─────────────────────────── the maps through the gaps ───────────────────────────

    private void CopyNeighbours()
    {
        var shifts = new Dictionary<(int, int, int), int>();
        for (int y = 0; y < _h; y++)
            for (int x = 0; x < _w; x++)
            {
                if (LandAt(x, y) != Land.Neighbour) continue;
                int n = _from[y * _w + x];
                var map = _neighbours[n];
                int nx = x - Margin - map.X, ny = y - Margin - map.Y;
                SkirtLayout.CopyTile(map.Layout, nx, ny, _skirt, x, y);
                var at = map.Layout.GetCornerHeights(nx, ny);
                if (map.Layout.GetTile(nx, ny) is TileRole.Water or TileRole.Bridge)
                {
                    Stand(x, y, new TileCornerHeights { NW = at.NW + map.Lift, NE = at.NE + map.Lift, SE = at.SE + map.Lift, SW = at.SW + map.Lift });
                    continue;
                }
                Stand(x, y, new TileCornerHeights
                {
                    NW = at.NW + Shift(n, x, y + 1), NE = at.NE + Shift(n, x + 1, y + 1), SE = at.SE + Shift(n, x + 1, y), SW = at.SW + Shift(n, x, y),
                });
                if (map.Layout.GetTile(nx, ny) != TileRole.Wall || map.From(x - Margin, y - Margin) is not ( <= GateAhead, <= GateAside)) continue;
                _skirt.SetTile(x, y, TileRole.Ground);
                Stand(x, y, Raised(_skirt.GetCornerHeights(x, y), -_wallHeight));
            }

        // The lift of one corner: the neighbour's own, and at the board's edge what brings the two grounds together.
        int Shift(int n, int vx, int vy)
        {
            if (shifts.TryGetValue((n, vx, vy), out int known)) return known;
            var map = _neighbours[n];
            int ex = Math.Clamp(vx - Margin, 0, _board.Width), ey = Math.Clamp(vy - Margin, 0, _board.Height);
            float ease = 1f - SkirtRelief.Smooth(SkirtLayout.VertexRing(vx, vy, Margin, _board) / BlendTiles);
            float gap = Ground(_board, ex, ey) is { } ours && Ground(map.Layout, ex - map.X, ey - map.Y) is { } theirs ? ours - theirs - map.Lift : 0f;
            return shifts[(n, vx, vy)] = map.Lift + (int)MathF.Round(gap * ease);
        }
    }

    private void Stand(int x, int y, TileCornerHeights at)
    {
        _skirt.SetCornerHeights(x, y, at);
        _skirt.SetElevation(x, y, TileCornerHeights.ToElevationsFloor(at.MinHeight));
    }

    private static TileCornerHeights Raised(TileCornerHeights at, int by) => new() { NW = at.NW + by, NE = at.NE + by, SE = at.SE + by, SW = at.SW + by };

    // ─────────────────────────── the ground of the woods ───────────────────────────

    /// <summary>Hold the corners the woods share with the board, a neighbour or a stream.</summary>
    private void PinGround()
    {
        for (int vy = 0; vy <= _h; vy++)
            for (int vx = 0; vx <= _w; vx++)
            {
                bool board = false, theirs = false;
                int? water = null;
                for (int y = vy - 1; y <= vy; y++)
                    for (int x = vx - 1; x <= vx; x++)
                    {
                        if (!_skirt.IsInBounds(x, y)) continue;
                        board |= LandAt(x, y) == Land.Board;
                        theirs |= LandAt(x, y) == Land.Neighbour;
                        if (LandAt(x, y) == Land.Stream) water = _skirt.GetCornerHeights(x, y).MaxHeight + TreeWalls.FieldWaterSinkUnits;
                    }
                int? held = board ? Ground(_board, vx - Margin, vy - Margin) : null;
                if (held == null && water != null) held = water - BankUnits;
                if (held == null && theirs) held = Ground(_skirt, vx, vy, Land.Neighbour);
                if (held is { } units) _relief.Pin(vx, vy, units);
            }
    }

    /// <summary>The lowest open ground at a corner of a layout, or null where none meets there.</summary>
    /// <param name="only">With it, only tiles of the skirt that hold this.</param>
    private int? Ground(MapLayout layout, int vx, int vy, Land? only = null)
    {
        int? lowest = null;
        for (int y = vy - 1; y <= vy; y++)
            for (int x = vx - 1; x <= vx; x++)
            {
                if (!layout.IsInBounds(x, y) || layout.GetTile(x, y) is TileRole.Empty or TileRole.Water) continue;
                if (only != null && LandAt(x, y) != only) continue;
                var at = layout.GetCornerHeights(x, y);
                int top = vy > y ? vx > x ? at.NE : at.NW : vx > x ? at.SE : at.SW;
                int ground = top - (layout.GetTile(x, y) switch { TileRole.Wall => _wallHeight, TileRole.Cover => SewerBoard.PillarHeightUnits, _ => 0 });
                lowest = Math.Min(lowest ?? ground, ground);
            }
        return lowest;
    }

    private bool Grows(int x, int y)
    {
        int ring = Ring(x, y);
        if (ring < TreesFrom) return false;
        for (int ny = Math.Max(y - ClearOfRoad, 0); ny <= Math.Min(y + ClearOfRoad, _h - 1); ny++)
            for (int nx = Math.Max(x - ClearOfRoad, 0); nx <= Math.Min(x + ClearOfRoad, _w - 1); nx++)
            {
                if (LandAt(nx, ny) != Land.Board && _skirt.GetSurface(nx, ny) == SurfaceType.Dirt) return false;
                if (Math.Max(Math.Abs(nx - x), Math.Abs(ny - y)) <= ClearOfWater && _skirt.GetTile(nx, ny) == TileRole.Water) return false;
            }
        float share = TreesNear + (TreesDeep - TreesNear) * Math.Clamp(ring / DeepRing, 0f, 1f);
        return MapHash.Hash01(x, y, _board.Seed + TreeSalt) < share;
    }
}
