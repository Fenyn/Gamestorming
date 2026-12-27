using Godot;
using Godot.Collections;
using Ungilded.World;

namespace Ungilded.Living;

/// <summary>
/// Somebody in the room above who now and then walks past the lamp: the light between the boards goes dark where they step, the lamp's
/// beam dips as they pass it, and a little dust comes loose from the boards behind them.
/// </summary>
public partial class LampWalker : Node
{
    private static readonly StringName WalkerName = "walker", OpenName = "beam_open", BeganName = "began", BoardsName = "boards";

    [Export] public RoomAir Air { get; set; } = null!;

    /// <summary>Shortest and longest wait between two walks, and before the first, in seconds.</summary>
    [Export] public Vector2 Wait { get; set; } = new(35f, 80f);
    [Export] public Vector2 FirstWait { get; set; } = new(6f, 14f);

    /// <summary>The walk goes from one end to the other along x, or back.</summary>
    [Export] public Vector2 Path { get; set; } = new(-0.8f, 4.8f);
    [Export] public float Pace { get; set; } = 0.75f;

    /// <summary>Where the walker is before the lamp, how near counts, and the share of the beam that gets past.</summary>
    [Export] public float LampX { get; set; } = 1.0f;
    [Export] public float LampReach { get; set; } = 0.75f;
    [Export(PropertyHint.Range, "0,1,0.05")] public float LeftOpen { get; set; } = 0.5f;

    /// <summary>The light between the boards, in a room that shows its ceiling.</summary>
    [Export] public ShaderMaterial? Cracks { get; set; }

    /// <summary>Every look that knows the beam, and the beam's own lights.</summary>
    [Export] public Array<ShaderMaterial> BeamLooks { get; set; } = new();
    [Export] public Array<Light3D> BeamLights { get; set; } = new();

    /// <summary>Lights of the beam that stand in another scene, such as the save point's, by their group.</summary>
    [Export] public StringName BeamGroup { get; set; } = "";

    /// <summary>The wall that takes the boards round the beam away with it when the camera is behind them. The beam, its dust and the
    /// walks go and come back with it; its lights stay on, without the dip.</summary>
    [Export] public CutHouse? BoardsGoWith { get; set; }

    /// <summary>Where the beam comes through the boards, in the room's own metres.</summary>
    [Export] public Vector3 BeamFrom { get; set; }

    /// <summary>The puffs of dust, and the x of each.</summary>
    [Export] public Array<ShaderMaterial> Falls { get; set; } = new();
    [Export] public float[] FallX { get; set; } = [];

    private readonly RandomNumberGenerator _rng = new();
    private readonly System.Collections.Generic.Dictionary<Light3D, float> _energies = new();
    private float _from, _way = 1f, _starts, _boards = 1f;

    /// <summary>The clock at which the walk now under way, or the next one, starts.</summary>
    public float Starts => _starts;

    public override void _Ready()
    {
        foreach (var light in BeamLights) _energies[light] = light.LightEnergy;
        foreach (var fall in Falls) fall.SetShaderParameter(BeganName, -1000f);
        Cracks?.SetShaderParameter("led", true);
        _starts = Air.Clock + _rng.RandfRange(FirstWait.X, FirstWait.Y);
        Turn();
        Shade(-100f);
    }

    public override void _Process(double delta)
    {
        float boards = BoardsGoWith == null ? 1f : 1f - BoardsGoWith.GoneAt(Air.ToGlobal(BeamFrom));
        bool moved = boards != _boards;
        _boards = boards;
        float gone = Air.Clock - _starts;
        if (gone < 0f)
        {
            if (moved) Shade(-100f);
            return;
        }
        if (!BeamGroup.IsEmpty)
            foreach (var node in GetTree().GetNodesInGroup(BeamGroup))
                if (node is Light3D light) _energies.TryAdd(light, light.LightEnergy);
        float before = _from + _way * Pace * Mathf.Max(gone - (float)delta, 0f);
        float x = _from + _way * Pace * gone;
        for (int i = 0; i < Falls.Count; i++)
            if ((before - FallX[i]) * (x - FallX[i]) <= 0f && before != x) Falls[i].SetShaderParameter(BeganName, Air.Clock);
        Shade(x);
        if (gone * Pace < Path.Y - Path.X) return;
        _starts = Air.Clock + _rng.RandfRange(Wait.X, Wait.Y);
        Turn();
        Shade(-100f);
    }

    private void Turn()
    {
        _way = _rng.Randf() < 0.5f ? 1f : -1f;
        _from = _way > 0f ? Path.X : Path.Y;
    }

    private void Shade(float x)
    {
        Cracks?.SetShaderParameter(WalkerName, x);
        float open = Mathf.Lerp(LeftOpen, 1f, Mathf.SmoothStep(0.15f, LampReach, Mathf.Abs(x - LampX)));
        foreach (var look in BeamLooks)
        {
            look.SetShaderParameter(OpenName, open);
            look.SetShaderParameter(BoardsName, _boards);
        }
        foreach (var (light, energy) in _energies)
            if (IsInstanceValid(light)) light.LightEnergy = energy * Mathf.Lerp(1f, open, _boards);
    }
}
