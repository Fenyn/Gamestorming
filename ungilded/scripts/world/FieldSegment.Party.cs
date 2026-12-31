using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Story;
using Ungilded.Terrain;
using static Ungilded.World.FloorPlane;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>Standing the party at a place that a save, or a start in the middle of the story, names.</summary>
public partial class FieldSegment
{
    /// <summary>Where the leader stands, or null off the rooms.</summary>
    public PlaceSave? PartyPlace()
    {
        if (Party.Walker == null) return null;
        var tile = GridSpace.WorldToGrid(Party.Walker.GlobalPosition);
        if (Floor.Plan.RoomAt(tile) is not { } screen) return null;
        // The tile of the scene, not of the layout: it stays the same when the map grows to the north or the west.
        var (corner, first) = (Floor.Plan.Offsets[screen], Floor.Plan.Screens[screen].Origin);
        var facing = Party.ParkedFacing(tile);
        return new PlaceSave
        {
            Screen = screen, Exit = Floor.Plan.Screens[screen].StartExit,
            X = tile.x - corner.x + first.x, Y = tile.y - corner.y + first.y, FacingX = facing.X, FacingY = facing.Y,
        };
    }

    /// <summary>Stand the party at <paramref name="place"/> on the built floor.</summary>
    public void StandAt(PlaceSave place)
    {
        var facing = new Vector2(place.FacingX, place.FacingY);
        var first = Floor.Plan.Screens[place.Screen].Origin;
        Party.PlaceParty(Floor.TileCentre(place.Screen, new PF2eVec(place.X - first.x, place.Y - first.y)), facing);
        if (facing != Vector2.Zero) Party.Walker?.Face(facing);
        Roamers.StartleRoamers();
        Camera.SnapToFollowTarget();
    }

    /// <summary>Stand the party where a walk from the start exit stops: on the nearest floor tile of the
    /// start screen's spot whose beat is <paramref name="beat"/>. A spot that waits for a key press
    /// leaves the party at the exit.</summary>
    public void StandAt(string beat)
    {
        if (Party.Walker == null) return;
        var from = Party.Walker.GlobalPosition;
        var tiles = new List<Vector3>();
        foreach (var spot in Floor.Plan.Screens[StartScreen].Spots)
        {
            if (spot.BeatId != beat || spot.Kind is not (StorySpotKind.Enter or StorySpotKind.Cross)) continue;
            for (int x = 0; x < spot.Size.x; x++)
                for (int y = 0; y < spot.Size.y; y++)
                {
                    var tile = new PF2eVec(spot.Tile.x + x, spot.Tile.y + y);
                    if (Floor.OpenFor(StartScreen, Floor.Plan.Global(StartScreen, tile))) tiles.Add(Floor.TileCentre(StartScreen, tile));
                }
        }
        if (tiles.Count == 0) return;
        var at = tiles.MinBy(t => Flat(t - from).LengthSquared());
        var way = Flat(at - from);
        Party.Walker.Teleport(at);
        Party.Walker.Face(way);
        Party.Companion?.PlaceBehind(at, way);
        Camera.SnapToFollowTarget();
    }
}
