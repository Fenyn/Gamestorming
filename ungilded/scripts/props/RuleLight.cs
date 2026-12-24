using Godot;
using PF2e.Utilities;

namespace Ungilded.Props;

/// <summary>
/// The rules side of a placed or carried light: the bright and dim radii the PF2e rules give it.
/// It sits beside the light the player sees (a wall torch, a hand lantern) so the board's light
/// levels come from the same sources as its look.
/// </summary>
[Tool]
public partial class RuleLight : Node
{
    [Export] public string LightName { get; set; } = "Torch";

    /// <summary>Bright light radius, feet.</summary>
    [Export] public int BrightFeet { get; set; } = 20;

    /// <summary>Outer edge of the dim light, feet from the source.</summary>
    [Export] public int DimFeet { get; set; } = 40;

    [Export] public bool Magical { get; set; }

    /// <summary>Spell rank of a magical light.</summary>
    [Export] public int Rank { get; set; }

    /// <summary>The light the player sees, which goes out with the rules' light. Optional.</summary>
    [Export] public FlickerLight? Light { get; set; }

    /// <summary>The flame, hidden once the light is out. Optional.</summary>
    [Export] public Node3D? Flame { get; set; }

    /// <summary>Seconds the light takes to go out.</summary>
    [Export] public float FadeSeconds { get; set; } = 0.5f;

    private LightSource? _source;

    /// <summary>A new Core light source with these radii. The light and flame follow the newest one.</summary>
    public LightSource ToSource() => _source = new()
    {
        Name = LightName, BrightRadiusFeet = BrightFeet, DimRadiusFeet = DimFeet, Magical = Magical, Rank = Rank, Fire = !Magical,
    };

    public override void _Process(double delta)
    {
        if (_source == null) return;
        if (Light != null) Light.Level = Mathf.MoveToward(Light.Level, _source.Lit ? 1f : 0f, (float)delta / Mathf.Max(FadeSeconds, 0.01f));
        if (Flame != null) Flame.Visible = _source.Lit;
    }
}
