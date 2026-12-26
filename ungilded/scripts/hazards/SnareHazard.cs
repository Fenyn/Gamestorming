using System.Collections.Generic;
using Godot;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Hazards;

/// <summary>A noose held down by a bent sapling, which snaps upright.</summary>
public partial class SnareHazard : HazardModel
{
    /// <summary>The sapling as it stands afterwards, its foot at its own origin.</summary>
    [Export] public Node3D Sapling { get; set; } = null!;
    /// <summary>How far it is bent toward the noose when it lets go.</summary>
    [Export] public float BentDegrees { get; set; } = 65f;
    [Export] public float SwaySeconds { get; set; } = 1.1f;

    protected override void Spring(Tween tween, IReadOnlyList<PF2eVec> tiles)
    {
        Show(true, true);
        Sapling.RotationDegrees = new Vector3(BentDegrees, 0f, 0f);
        var sway = CreateTween();
        sway.TweenProperty(Sapling, "rotation_degrees:x", 0f, SwaySeconds).SetTrans(Tween.TransitionType.Elastic).SetEase(Tween.EaseType.Out);
        tween.TweenInterval(HitSeconds);
    }
}
