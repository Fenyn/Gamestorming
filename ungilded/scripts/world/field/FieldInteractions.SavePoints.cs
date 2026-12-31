using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>Save points: <see cref="SavePoint"/> at the back of each Save spot. The interact key on it raises <see cref="FieldSegment.SaveUsed"/>, as
/// often as the player likes.</summary>
public partial class FieldInteractions
{
    /// <summary>What stands on a Save spot.</summary>
    [Export] public PackedScene? SavePointScene { get; set; }

    /// <summary>Metres from the back edge of the spot to the middle of what stands there.</summary>
    [Export] public float SavePointInset { get; set; } = 0.33f;

    /// <summary>Metres from the floor of the spot up to its foot, where the room has a block for it.</summary>
    [Export] public float SavePointLift { get; set; }

    private SavePoint? _usedSavePoint;

    internal void UseSavePoint(StorySpot spot) => _usedSavePoint = spot.GetChildren().OfType<SavePoint>().FirstOrDefault();

    /// <summary>The point used last shows that the run was saved.</summary>
    internal void PlaySaved() => _usedSavePoint?.PlaySaved();

    private void AddSavePoint(StorySpot spot)
    {
        if (spot.Kind != StorySpotKind.Save || SavePointScene == null) return;
        var point = SavePointScene.Instantiate<Node3D>();
        spot.AddChild(point);
        // At the back of the spot, against whatever stands there, facing the camera the room starts with.
        // A room that starts at 45 degrees gets 0, so its statue stands square to the walls. Multiples of 90 stay as they are.
        float yaw = Mathf.Snapped(_floor.Plan.Screens[spot.ScreenId].StartYaw - 45f, 90f);
        var away = FieldSites.Away(yaw);
        float depth = away.X != 0 ? spot.Size.X : spot.Size.Y;
        point.GlobalPosition = spot.GlobalPosition + new Vector3(away.X, 0f, away.Y) * (depth * 0.5f - SavePointInset) + Vector3.Up * SavePointLift;
        point.GlobalRotationDegrees = new Vector3(0f, yaw, 0f);
    }
}
