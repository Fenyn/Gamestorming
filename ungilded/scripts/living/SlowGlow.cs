using Godot;
using Godot.Collections;

namespace Ungilded.Living;

/// <summary>A glow that breathes: its lights and its disc rise and fall together, slowly and never quite the same.</summary>
public partial class SlowGlow : Node
{
    /// <summary>Without one it keeps time by itself.</summary>
    [Export] public RoomAir? Air { get; set; }
    [Export] public Array<Light3D> Lights { get; set; } = new();
    [Export] public BaseMaterial3D? Disc { get; set; }

    /// <summary>Seconds of one breath, and how much of the glow it takes.</summary>
    [Export] public float Seconds { get; set; } = 6.5f;
    [Export(PropertyHint.Range, "0,1,0.01")] public float Swing { get; set; } = 0.16f;

    private float[] _energies = [];
    private float _own;

    public override void _Ready()
    {
        _energies = new float[Lights.Count];
        for (int i = 0; i < _energies.Length; i++) _energies[i] = Lights[i].LightEnergy;
    }

    public override void _Process(double delta)
    {
        _own += (float)delta;
        float turn = (Air?.Clock ?? _own) * Mathf.Tau / Seconds;
        float level = 1f + Swing * (0.8f * Mathf.Sin(turn) + 0.2f * Mathf.Sin(turn * 0.37f + 1f));
        for (int i = 0; i < _energies.Length; i++) Lights[i].LightEnergy = _energies[i] * level;
        if (Disc != null) Disc.AlbedoColor = new Color(level, level, level);
    }
}
