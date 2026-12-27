using Godot;
using Ungilded.Content;
using Ungilded.Terrain;

namespace Ungilded.Combat;

/// <summary>The picture a hosted fight shows, for a scene that goes on from it.</summary>
public partial class CombatScene
{
    /// <summary>The camera now. <paramref name="offsetX"/> and <paramref name="offsetZ"/>: metres from the board's corner to the map's.</summary>
    public FightView ViewOnMap(float offsetX, float offsetZ)
    {
        var pivot = _cameraRig.GlobalPosition;
        var tile = GridSpace.WorldToGrid(pivot);
        float floor = _board.Heights?.CenterY(tile) ?? 0f;
        var pose = _cameraRig.Pose;
        return new FightView(pivot.X + offsetX, pivot.Y - floor, pivot.Z + offsetZ, pose.Yaw, pose.Pitch, _cameraRig.ViewDistance, _cameraRig.Composition.X, _cameraRig.Composition.Y);
    }
}
