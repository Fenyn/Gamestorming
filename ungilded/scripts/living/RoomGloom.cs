using Godot;
using Godot.Collections;

namespace Ungilded.Living;

/// <summary>
/// How bright a dim room is, in one number: its lamps, candles, daylight, all-round light and glass go up and down together.
/// Lights that must keep their strength, such as a statue's own, are left off the list.
/// </summary>
public partial class RoomGloom : Node
{
    private static readonly StringName DayName = "day";

    /// <summary>1 is the room as its scene sets it. 0.85 is a step darker, 1.15 a step brighter.</summary>
    [Export(PropertyHint.Range, "0.3,2,0.05")] public float Brightness { get; set; } = 1f;

    [Export] public Array<Light3D> Lights { get; set; } = new();
    [Export] public ReflectionProbe? AllRound { get; set; }
    [Export] public Array<ShaderMaterial> Glass { get; set; } = new();

    private bool _set;

    // Flickering lights note their strength in _Ready, which runs after every _EnterTree.
    public override void _EnterTree()
    {
        if (_set) return;
        _set = true;
        foreach (var light in Lights) light.LightEnergy *= Brightness;
        if (AllRound != null) AllRound.AmbientColorEnergy *= Brightness;
        foreach (var glass in Glass) glass.SetShaderParameter(DayName, Brightness);
    }
}
