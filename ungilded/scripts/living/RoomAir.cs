using Godot;
using Godot.Collections;

namespace Ungilded.Living;

/// <summary>
/// The air of an old room: one clock and one slow draught for its dust, smoke, flames, haze, ivy, cloth and webs, and how much there
/// is of each. 1 is the amount each was made with. A change shows at once. The node stands at the room's own origin.
/// </summary>
public partial class RoomAir : Node3D
{
    private static readonly StringName ClockName = "clock", DraughtName = "draught", AmountName = "amount", RoomName = "room";

    [Export(PropertyHint.Range, "0,2,0.05")] public float Dust { get; set; } = 1f;
    [Export(PropertyHint.Range, "0,2,0.05")] public float Shaft { get; set; } = 1f;
    [Export(PropertyHint.Range, "0,2,0.05")] public float Smoke { get; set; } = 1f;
    [Export(PropertyHint.Range, "0,2,0.05")] public float Haze { get; set; } = 1f;
    [Export(PropertyHint.Range, "0,2,0.05")] public float Draught { get; set; } = 1f;

    /// <summary>The clock at the start. Below 0 each visit starts at a moment of its own.</summary>
    [Export] public float StartClock { get; set; } = -1f;

    [ExportGroup("Looks")]
    [Export] public Array<ShaderMaterial> DustLooks { get; set; } = new();
    [Export] public Array<ShaderMaterial> ShaftLooks { get; set; } = new();
    [Export] public Array<ShaderMaterial> SmokeLooks { get; set; } = new();
    [Export] public Array<ShaderMaterial> HazeLooks { get; set; } = new();

    /// <summary>What only stirs: flames, ivy, cloth, webs.</summary>
    [Export] public Array<ShaderMaterial> StirredLooks { get; set; } = new();

    /// <summary>Seconds. Lights and sprites of the room read it, so they agree with the shaders.</summary>
    public float Clock { get; private set; }

    public override void _EnterTree()
    {
        Clock = StartClock >= 0f ? StartClock : (float)GD.RandRange(100.0, 2000.0);
        Tell();
    }

    public override void _Process(double delta)
    {
        // A long frame must not throw the dust about.
        Clock += Mathf.Min((float)delta, 0.1f);
        Tell();
    }

    private void Tell()
    {
        Tell(DustLooks, Dust);
        Tell(ShaftLooks, Shaft);
        Tell(SmokeLooks, Smoke);
        Tell(HazeLooks, Haze);
        Tell(StirredLooks, null);
    }

    private void Tell(Array<ShaderMaterial> looks, float? amount)
    {
        foreach (var look in looks)
        {
            look.SetShaderParameter(ClockName, Clock);
            look.SetShaderParameter(DraughtName, Draught);
            look.SetShaderParameter(RoomName, GlobalPosition);
            if (amount is { } much) look.SetShaderParameter(AmountName, much);
        }
    }
}
