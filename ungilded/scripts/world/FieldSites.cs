using System;
using System.Collections.Generic;
using System.Linq;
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

    /// <summary>A screen's authored props, a chest on each of its Chest spots and the tiles a save point keeps clear, in
    /// board tiles. A grate only packs of the other mode climb out of is left out: <paramref name="tutorial"/>
    /// is the run's mode, or null to keep them all.</summary>
    public static IEnumerable<PropSite> Props(ScreenDefinition screen, MapLayout board, Func<PF2eVec, PF2eVec> toBoard, bool? tutorial = null)
    {
        foreach (var prop in screen.Props)
            if (prop.Kind != PropKind.Grate || tutorial is not { } mode || GrateIsUsed(screen, prop.Tile, mode)) yield return prop with { Tile = Board(toBoard(new PF2eVec(prop.Tile.X, prop.Tile.Y))) };
        foreach (var spot in screen.Spots)
        {
            if (spot.Kind == StorySpotKind.Save)
            {
                for (int y = 0; y < spot.Size.y; y++)
                    for (int x = 0; x < spot.Size.x; x++)
                        yield return new PropSite(Board(toBoard(new PF2eVec(spot.Tile.x + x, spot.Tile.y + y))), PropKind.Statue, ClimbSite.NoWall);
                continue;
            }
            if (spot.Kind != StorySpotKind.Chest) continue;
            var tile = toBoard(spot.Tile);
            yield return new PropSite(Board(tile), PropKind.Chest, WallSide(board, tile));
        }
    }

    /// <summary>True unless every pack that climbs out of the grate on <paramref name="tile"/> stands in the other mode.</summary>
    private static bool GrateIsUsed(ScreenDefinition screen, Vector2I tile, bool tutorial)
    {
        var packs = screen.Packs.Where(p => p.Grates.Any(g => g.x == tile.X && g.y == tile.Y)).ToList();
        return packs.Count == 0 || packs.Any(p => p.StandsIn(tutorial));
    }

    /// <summary>A ladder or stairs on the board tile of a climb exit: down when it leads to a lower
    /// floor, up when to a higher one, leaning on the first wall beside it, or
    /// turned to <paramref name="yaw"/> with none. <paramref name="side"/> names the wall instead.</summary>
    public static ClimbSite Climb(MapLayout board, PF2eVec tile, int floor, int targetFloor, bool stairs, float yaw, int? side = null) =>
        new(Board(tile), targetFloor < floor ? ClimbKind.Down : ClimbKind.Up, side ?? WallSide(board, tile), stairs, yaw);

    /// <summary>The steps to the street on every exit of <paramref name="screen"/> that leaves the field
    /// from inside it, on the board tile <paramref name="toBoard"/> gives.</summary>
    public static IEnumerable<ClimbSite> StreetClimbs(ScreenDefinition screen, MapLayout board, System.Func<PF2eVec, PF2eVec> toBoard)
    {
        foreach (var exit in screen.Exits)
        {
            if (!exit.LeavesField || exit.Doorway || SegmentLayout.EdgeStep(screen, exit.Tile) != null) continue;
            var tile = toBoard(exit.Tile);
            yield return new ClimbSite(Board(tile), ClimbKind.Street, StreetSide(board, tile, screen.StartYaw), exit.Stairs, screen.StartYaw);
        }
    }

    /// <summary>One tile step away from a camera at <paramref name="yaw"/>, along x and z.</summary>
    public static Vector2I Away(float yaw) =>
        new(-Mathf.RoundToInt(Mathf.Sin(Mathf.DegToRad(yaw))), -Mathf.RoundToInt(Mathf.Cos(Mathf.DegToRad(yaw))));

    /// <summary>The wall beside <paramref name="tile"/> whose steps climb away from a camera at
    /// <paramref name="yaw"/>, so their fronts face it, or the first wall there is.</summary>
    private static int StreetSide(MapLayout board, PF2eVec tile, float yaw)
    {
        var away = Away(yaw);
        for (int side = 0; side < Sides.Length; side++)
            if (new Vector2I(-Sides[side].y, Sides[side].x) == away && board.GetTile(tile.x + Sides[side].x, tile.y + Sides[side].y) == TileRole.Wall)
                return side;
        return WallSide(board, tile);
    }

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
