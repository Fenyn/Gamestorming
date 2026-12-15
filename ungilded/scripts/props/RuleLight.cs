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

    /// <summary>A new Core light source with these radii.</summary>
    public LightSource ToSource() => new()
    {
        Name = LightName, BrightRadiusFeet = BrightFeet, DimRadiusFeet = DimFeet, Magical = Magical, Rank = Rank,
    };
}
