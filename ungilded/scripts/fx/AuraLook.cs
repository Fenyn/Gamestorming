using Godot;

namespace Ungilded.Fx;

/// <summary>How the ground inside an aura moves: a drifting haze, rings that pass through it, or a slow glow.</summary>
public enum AuraMotion { Haze, Ripple, Glow }

/// <summary>What one kind of lasting aura shows on the squares it covers.</summary>
[GlobalClass]
public partial class AuraLook : Resource
{
    [Export] public Color Tint { get; set; } = new(0.6f, 0.6f, 0.6f);
    [Export] public Color Rim { get; set; } = new(0.8f, 0.8f, 0.8f);
    [Export] public AuraMotion Motion { get; set; }
    /// <summary>Opacity of the ground at its thickest.</summary>
    [Export(PropertyHint.Range, "0,1,0.01")] public float Fill { get; set; } = 0.2f;
    [Export(PropertyHint.Range, "0,1,0.01")] public float RimStrength { get; set; } = 0.5f;
    /// <summary>Drift of the haze or travel of the rings in squares a second. Below 0 the rings close in.</summary>
    [Export] public float Speed { get; set; } = 0.35f;
    [Export(PropertyHint.Range, "0,2,0.05")] public float MotesPerSquare { get; set; } = 0.35f;
    /// <summary>Size of a mote in metres.</summary>
    [Export] public float MoteSize { get; set; } = 0.14f;
    /// <summary>How fast the motes rise, metres a second.</summary>
    [Export] public float MoteRise { get; set; } = 0.3f;
    /// <summary>What rises from the floor of its squares, one of these at each place. None for most auras.</summary>
    [Export] public Mesh[] Growth { get; set; } = System.Array.Empty<Mesh>();
    [Export] public float GrowthPerSquare { get; set; } = 2;
}
