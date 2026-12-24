using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.World;

/// <summary>
/// What a figure standing in a room can see of it. The room's floor is split into areas, rectangles that
/// walls do not break up, and each tile knows how much of every area is in a straight line of sight from
/// it. Working by area keeps the walls from changing at every step.
/// </summary>
public sealed class RoomSight
{
    /// <summary>An area smaller than this many tiles joins the one it shares the longest edge with.</summary>
    private const int MinAreaTiles = 4;

    /// <summary>An area larger than this counts as this large, so a long corridor is in view from its corner.</summary>
    private const int FullAreaTiles = 24;

    /// <summary>Points tested per tile along a sight line.</summary>
    private const int SamplesPerTile = 8;

    private readonly List<List<(int X, int Y)>> _areas;
    private readonly Dictionary<(int X, int Y), int> _areaOf = new();
    private readonly Dictionary<(int X, int Y), float[]> _seen = new();

    public int AreaCount => _areas.Count;
    public IReadOnlyList<IReadOnlyList<(int X, int Y)>> Areas => _areas;

    /// <param name="floor">The room's floor.</param>
    /// <param name="blocks">Whether a tile stops a sight line.</param>
    public RoomSight(IEnumerable<(int X, int Y)> floor, Func<int, int, bool> blocks)
    {
        _areas = Split(floor.ToHashSet());
        for (int a = 0; a < _areas.Count; a++)
            foreach (var tile in _areas[a]) _areaOf[tile] = a;
        foreach (var from in _areaOf.Keys)
        {
            var share = _seen[from] = new float[_areas.Count];
            for (int a = 0; a < _areas.Count; a++)
                share[a] = a == _areaOf[from] ? 1f : (float)_areas[a].Count(to => Clear(from, to, blocks)) / Math.Min(_areas[a].Count, FullAreaTiles);
        }
    }

    /// <summary>The area that holds <paramref name="tile"/>, and the tiles of it that no other area has in sight.
    /// Null when the room has no such tile.</summary>
    public (HashSet<(int X, int Y)> Area, HashSet<(int X, int Y)> Unseen)? PassageOf((int X, int Y) tile, Func<int, int, bool> blocks)
    {
        if (!_areaOf.TryGetValue(tile, out int own)) return null;
        var others = _areaOf.Where(t => t.Value != own).Select(t => t.Key).ToList();
        return (_areas[own].ToHashSet(), _areas[own].Where(to => !others.Any(from => Clear(from, to, blocks))).ToHashSet());
    }

    /// <summary>One bit per area in view of figures on <paramref name="tiles"/>. An area comes into view when
    /// <paramref name="enter"/> of it is seen and stays while <paramref name="leave"/> of it is. Of a large area
    /// that part of <see cref="FullAreaTiles"/> tiles is enough.
    /// <paramref name="before"/> is the last answer, 0 for none. 0 when no figure stands in the room.</summary>
    public ulong InView(IEnumerable<(int X, int Y)> tiles, ulong before, float enter, float leave)
    {
        ulong view = 0;
        foreach (var tile in tiles)
        {
            if (!_seen.TryGetValue(tile, out var share)) continue;
            for (int a = 0; a < share.Length; a++)
                if (share[a] >= ((before >> a & 1) != 0 ? leave : enter)) view |= 1ul << a;
        }
        return view;
    }

    /// <summary>The floor of the areas in <paramref name="view"/>.</summary>
    public HashSet<(int X, int Y)> Floor(ulong view)
        => Enumerable.Range(0, _areas.Count).Where(a => (view >> a & 1) != 0).SelectMany(a => _areas[a]).ToHashSet();

    /// <summary>Every answer <see cref="InView"/> gives one figure that has just come into the room.</summary>
    public IEnumerable<ulong> Views(float enter) => _seen.Keys.Select(t => InView(new[] { t }, 0, enter, enter)).Distinct();

    private static bool Clear((int X, int Y) from, (int X, int Y) to, Func<int, int, bool> blocks)
    {
        int dx = to.X - from.X, dy = to.Y - from.Y;
        int steps = Math.Max(Math.Abs(dx), Math.Abs(dy)) * SamplesPerTile;
        for (int i = 1; i < steps; i++)
        {
            float t = (float)i / steps;
            if (blocks((int)MathF.Floor(from.X + 0.5f + dx * t), (int)MathF.Floor(from.Y + 0.5f + dy * t))) return false;
        }
        return true;
    }

    /// <summary>The largest rectangle of the floor left, again and again; then the small ones join a neighbour.</summary>
    private static List<List<(int X, int Y)>> Split(HashSet<(int X, int Y)> left)
    {
        var areas = new List<List<(int X, int Y)>>();
        while (left.Count > 0)
        {
            (int X, int Y, int W, int H) best = default;
            foreach (var (x, y) in left.OrderBy(t => t.Y).ThenBy(t => t.X))
            {
                int width = int.MaxValue;
                for (int h = 0; left.Contains((x, y + h)); h++)
                {
                    int w = 0;
                    while (w < width && left.Contains((x + w, y + h))) w++;
                    width = w;
                    if (width * (h + 1) > best.W * best.H) best = (x, y, width, h + 1);
                }
            }
            var area = new List<(int X, int Y)>();
            for (int y = 0; y < best.H; y++)
                for (int x = 0; x < best.W; x++) area.Add((best.X + x, best.Y + y));
            left.ExceptWith(area);
            areas.Add(area);
        }
        // Smallest first, so slivers join each other before they join a room.
        while (areas.Count > 1)
        {
            var small = areas.Where(a => a.Count < MinAreaTiles || areas.Count > 64).OrderBy(a => a.Count).FirstOrDefault(a => Touching(a) != null);
            if (small == null) break;
            Touching(small)!.AddRange(small);
            areas.Remove(small);
        }
        return areas;

        List<(int X, int Y)>? Touching(List<(int X, int Y)> area)
        {
            List<(int X, int Y)>? most = null;
            int edge = 0;
            foreach (var other in areas)
            {
                if (other == area) continue;
                int shared = area.Sum(t => other.Count(o => Math.Abs(o.X - t.X) + Math.Abs(o.Y - t.Y) == 1));
                if (shared > edge) (most, edge) = (other, shared);
            }
            return most;
        }
    }
}
