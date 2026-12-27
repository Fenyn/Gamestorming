using System;
using System.Linq;
using Godot;
using Ungilded.Story;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>Save points: <see cref="SavePoint"/> at the back of each Save spot. The interact key on it raises <see cref="SaveUsed"/>, as
/// often as the player likes.</summary>
public partial class FieldSegment
{
    /// <summary>What stands on a Save spot.</summary>
    [Export] public PackedScene? SavePointScene { get; set; }

    /// <summary>Metres from the back edge of the spot to the middle of what stands there.</summary>
    [Export] public float SavePointInset { get; set; } = 0.33f;

    /// <summary>Metres from the floor of the spot up to its foot, where the room has a block for it.</summary>
    [Export] public float SavePointLift { get; set; }

    /// <summary>The player used a save point while the party was free.</summary>
    public event Action? SaveUsed;

    private SavePoint? _usedSavePoint;

    private void AddSavePoint(StorySpot spot)
    {
        if (spot.Kind != StorySpotKind.Save || SavePointScene == null) return;
        var point = SavePointScene.Instantiate<Node3D>();
        spot.AddChild(point);
        // At the back of the spot, against whatever stands there, facing the camera the room starts with.
        // A room that starts at 45 degrees gets 0, so its statue stands square to the walls. Multiples of 90 stay as they are.
        float yaw = Mathf.Snapped(Plan.Screens[spot.ScreenId].StartYaw - 45f, 90f);
        var away = FieldSites.Away(yaw);
        float depth = away.X != 0 ? spot.Size.X : spot.Size.Y;
        point.GlobalPosition = spot.GlobalPosition + new Vector3(away.X, 0f, away.Y) * (depth * 0.5f - SavePointInset) + Vector3.Up * SavePointLift;
        point.GlobalRotationDegrees = new Vector3(0f, yaw, 0f);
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
        // The tile of the scene, not of the layout: it stays the same when the map grows to the north or the west.
        var (corner, first) = (Plan.Offsets[screen], Plan.Screens[screen].Origin);
        var facing = ParkedFacing(tile);
        return new PlaceSave
        {
            Screen = screen, Exit = Plan.Screens[screen].StartExit,
            X = tile.x - corner.x + first.x, Y = tile.y - corner.y + first.y, FacingX = facing.X, FacingY = facing.Y,
        };
    }

    /// <summary>Stand the party at <paramref name="place"/> on the built floor.</summary>
    public void StandAt(PlaceSave place)
    {
        var facing = new Vector2(place.FacingX, place.FacingY);
        var first = Plan.Screens[place.Screen].Origin;
        PlaceParty(TileCentre(place.Screen, new PF2eVec(place.X - first.x, place.Y - first.y)), facing);
        if (facing != Vector2.Zero) Walker?.Face(facing);
        StartleRoamers();
        Camera.SnapToFollowTarget();
    }
}
