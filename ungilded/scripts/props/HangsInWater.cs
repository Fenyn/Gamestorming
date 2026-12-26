using Godot;

namespace Ungilded.Props;

/// <summary>Weed that grows from this node and hangs down in the scene. Standing water lifts it: it points up under deep
/// water, lies along a surface at its root, and hangs still when the water has gone.</summary>
public partial class HangsInWater : Node3D
{
    /// <summary>Metres from the root to the tip.</summary>
    [Export] public float Length { get; set; } = 0.5f;

    /// <summary>Degrees off upright it still leans out from its wall under deep water.</summary>
    [Export] public float LeanDegrees { get; set; } = 18f;

    public override void _Process(double delta)
    {
        float under = StandingWater.Over(this) is { } surface ? (surface - GlobalPosition.Y) / Length : -1f;
        float lift = Mathf.Min(Mathf.Acos(-Mathf.Clamp(under, -1f, 1f)), Mathf.Pi - Mathf.DegToRad(LeanDegrees));
        Rotation = Rotation with { X = -lift };
        // The strands under it sway by themselves (PropMotion). Out of the water nothing moves them.
        var mode = lift > 0f ? ProcessModeEnum.Inherit : ProcessModeEnum.Disabled;
        foreach (var strand in GetChildren())
            if (strand.ProcessMode != mode) strand.ProcessMode = mode;
    }
}
