using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.MapGen;
using PF2e.MapGen.Dungeons;

namespace Ungilded.Terrain;

/// <summary>The ground round an authored room that stays without trees: the ways out of it, and what lies between the camera and
/// the squares where people come in or a fight starts.</summary>
internal sealed class SkirtWays
{
    /// <summary>The camera looks from +x and +y, 35 degrees down. A tree 4 m high then hides the ground this far behind it, counted in x and y together.</summary>
    private const int HiddenSteps = 9;

    /// <summary>Half the width of what a tree hides, and of a gap where a way leaves. The gap widens by a tile every few rings.</summary>
    private const int HalfTree = 2, HalfWay = 1, RingsPerTile = 4;

    private readonly int _margin;
    private readonly List<RoomExit> _exits;
    private readonly List<PF2e.Vector2Int> _stands = new();
    private readonly MapLayout _board;

    internal SkirtWays(MapLayout board, int margin)
    {
        (_board, _margin) = (board, margin);
        _exits = board.RoomId is { } id && RoomCatalog.All.TryGetValue(id, out var room) ? room.Exits(board.Mirrored).ToList() : new();
        foreach (var exit in _exits) _stands.AddRange(RoomWalk.Squares(exit, board.Width, board.Height));
        foreach (var zone in board.DeploymentZones ?? Array.Empty<DeploymentZoneData>())
            for (int x = Math.Min(zone.CornerA.x, zone.CornerB.x); x <= Math.Max(zone.CornerA.x, zone.CornerB.x); x++)
                for (int y = Math.Min(zone.CornerA.y, zone.CornerB.y); y <= Math.Max(zone.CornerA.y, zone.CornerB.y); y++)
                    _stands.Add(new PF2e.Vector2Int(x, y));
    }

    /// <summary>True when no tree may stand on a skirt tile.</summary>
    internal bool Keeps(int sx, int sy)
    {
        int x = sx - _margin, y = sy - _margin;
        return _exits.Any(exit => OnWay(exit, x, y)) || _stands.Any(at => Hides(x - at.x, y - at.y));
    }

    private static bool Hides(int x, int y) => x + y is > 0 and <= HiddenSteps && Math.Abs(x - y) <= HalfTree;

    private bool OnWay(RoomExit exit, int x, int y)
    {
        var (ring, along) = exit.Side switch
        {
            RoomSide.West => (-x, y),
            RoomSide.East => (x - _board.Width + 1, y),
            RoomSide.North => (y - _board.Height + 1, x),
            _ => (-y, x),
        };
        int half = HalfWay + ring / RingsPerTile;
        return ring > 0 && along >= exit.From - half && along <= exit.To + half;
    }
}
