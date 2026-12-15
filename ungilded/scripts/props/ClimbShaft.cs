using Godot;

namespace Ungilded.Props;

/// <summary>The light falling down a shaft over a climb up. It fades in after the floor is built,
/// so the party arrives into dark and the shaft comes up with the fade.</summary>
public partial class ClimbShaft : Node3D
{
    [Export] public SpotLight3D Light { get; set; } = null!;

    /// <summary>Seconds the light takes to reach its authored energy.</summary>
    [Export] public float FadeSeconds { get; set; } = 0.2f;

    public override void _Ready()
    {
        float energy = Light.LightEnergy;
        Light.LightEnergy = 0f;
        CreateTween().TweenProperty(Light, new NodePath(Light3D.PropertyName.LightEnergy), energy, FadeSeconds);
    }
}
