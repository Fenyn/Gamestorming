using Godot;

namespace Ungilded.Living;

/// <summary>The light of one or more candles. It follows their flames: a little with each, less than the flame itself moves.</summary>
public partial class CandleLight : OmniLight3D
{
    [Export] public RoomAir Air { get; set; } = null!;

    /// <summary>Numbers of the flames in the room's flame look.</summary>
    [Export] public int[] Flames { get; set; } = [];

    /// <summary>Share of the light one flame's gutter takes, when it is the only flame.</summary>
    [Export(PropertyHint.Range, "0,1,0.01")] public float GutterShare { get; set; } = 0.35f;

    private float _energy;

    public override void _Ready() => _energy = LightEnergy;

    public override void _Process(double delta)
    {
        if (Flames.Length == 0) return;
        float t = Air.Clock, sum = 0f;
        foreach (int id in Flames)
            sum += 0.025f * Mathf.Sin(t * 5.3f + id * 1.7f) + 0.03f * Mathf.Sin(t * 1.3f + id) - GutterShare * AirMath.FlameGutter(id, t);
        LightEnergy = _energy * (1f + sum / Flames.Length - 0.05f * AirMath.Gust(GlobalPosition.X - Air.GlobalPosition.X, t) * Air.Draught);
    }
}
