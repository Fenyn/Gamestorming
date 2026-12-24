using System;
using System.Linq;
using Godot;
using Ungilded.Story;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>Save points: <see cref="SavePoint"/> on the middle of each Save spot. The interact key on it raises <see cref="SaveUsed"/>, as
/// often as the player likes.</summary>
public partial class FieldSegment
{
    /// <summary>What stands on a Save spot.</summary>
    [Export] public PackedScene? SavePointScene { get; set; }

    /// <summary>The player used a save point while the party was free.</summary>
    public event Action? SaveUsed;

    private SavePoint? _usedSavePoint;

    private void AddSavePoint(StorySpot spot)
    {
        if (spot.Kind != StorySpotKind.Save || SavePointScene == null) return;
        var point = SavePointScene.Instantiate<Node3D>();
        spot.AddChild(point);
        // The palm opens toward the camera the room starts with.
        point.GlobalRotationDegrees = new Vector3(0f, Plan.Screens[spot.ScreenId].StartYaw, 0f);
    }

    /// <summary>Say over the save point whether the run was saved.</summary>
    public void ShowSaved(bool saved)
    {
        ShowLabel(saved ? "Saved" : "Not saved");
        if (saved) _usedSavePoint?.PlaySaved();
    }

    /// <summary>Where the leader stands, or null off the rooms.</summary>
    public PlaceSave? PartyPlace()
    {
        if (Walker == null) return null;
        var tile = GridSpace.WorldToGrid(Walker.GlobalPosition);
        if (Plan.RoomAt(tile) is not { } screen) return null;
        var corner = Plan.Offsets[screen];
        var facing = ParkedFacing(tile);
        return new PlaceSave
        {
            Screen = screen, Exit = Plan.Screens[screen].StartExit,
            X = tile.x - corner.x, Y = tile.y - corner.y, FacingX = facing.X, FacingY = facing.Y,
        };
    }

    /// <summary>Stand the party at <paramref name="place"/> on the built floor.</summary>
    public void StandAt(PlaceSave place)
    {
        var facing = new Vector2(place.FacingX, place.FacingY);
        PlaceParty(TileCentre(place.Screen, new PF2eVec(place.X, place.Y)), facing);
        if (facing != Vector2.Zero) Walker?.Face(facing);
        StartleRoamers();
        Camera.SnapToFollowTarget();
    }
}
