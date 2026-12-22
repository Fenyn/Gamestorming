using System;
using System.Collections.Generic;
using Godot;
using PF2e.MapGen;
using Ungilded.Look;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// What a field build hands the dressing besides torches: the authored props and a chest on every
/// Chest spot (<see cref="PropSite"/>), and a ladder or stairs on every climb exit
/// (<see cref="ClimbSite"/>). Tiles come out in the board tiles of the layout the caller builds;
/// <paramref name="toBoard"/> maps a screen's layout tile there.
/// </summary>
public static class FieldSites
{
    /// <summary>North, east, south, west, as <see cref="AuthoredTorch"/> numbers its sides.</summary>
    private static readonly PF2eVec[] Sides = FloorPlan.Sides;

    /// <summary>A screen's authored props and a chest on each of its Chest spots, in board tiles.</summary>
    public static IEnumerable<PropSite> Props(ScreenDefinition screen, MapLayout board, Func<PF2eVec, PF2eVec> toBoard)
    {
        foreach (var prop in screen.Props)
            yield return prop with { Tile = Board(toBoard(new PF2eVec(prop.Tile.X, prop.Tile.Y))) };
        foreach (var spot in screen.Spots)
        {
            if (spot.Kind != StorySpotKind.Chest) continue;
            var tile = toBoard(spot.Tile);
            yield return new PropSite(Board(tile), PropKind.Chest, WallSide(board, tile));
        }
    }

    /// <summary>A ladder or stairs on the board tile of a climb exit: down when it leads to a lower
    /// floor, up when to a higher one, leaning on the first wall beside it, or
    /// turned to <paramref name="yaw"/> with none.</summary>
    public static ClimbSite Climb(MapLayout board, PF2eVec tile, int floor, int targetFloor, bool stairs, float yaw) =>
        new(Board(tile), targetFloor < floor ? ClimbKind.Down : ClimbKind.Up, WallSide(board, tile), stairs, yaw);

    /// <summary>A screen built alone: a ladder or stairs of unknown direction on every exit that is
    /// not on a screen edge (a jump), in the screen's own layout tiles.</summary>
    public static IEnumerable<ClimbSite> UnknownClimbs(ScreenDefinition screen)
    {
        foreach (var exit in screen.Exits)
            if (!exit.LeavesField && SegmentLayout.EdgeStep(screen, exit.Tile) == null)
                yield return new ClimbSite(Board(exit.Tile), ClimbKind.Unknown, WallSide(screen.Layout, exit.Tile), exit.Stairs, screen.StartYaw);
    }

    /// <summary>The side of <paramref name="tile"/> with a wall beside it, north first, or
    /// <see cref="ClimbSite.NoWall"/>.</summary>
    public static int WallSide(MapLayout board, PF2eVec tile)
    {
        for (int side = 0; side < Sides.Length; side++)
            if (board.GetTile(tile.x + Sides[side].x, tile.y + Sides[side].y) == TileRole.Wall) return side;
        return ClimbSite.NoWall;
    }

    private static Vector2I Board(PF2eVec tile) => new(tile.x, tile.y);
}
