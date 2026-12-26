using Godot;

namespace Ungilded.Props;

/// <summary>
/// Small endless movement for the node it is: weed that sways from its root, a plank that bobs, a straw that drifts
/// down a channel, a pour that weakens. Each part at zero does nothing, and they add up. The rest pose is the pose in
/// the scene.
/// </summary>
public partial class PropMotion : Node3D
{
    /// <summary>Metres up and down, and seconds for one bob.</summary>
    [Export] public float Bob { get; set; }
    [Export] public float BobSeconds { get; set; } = 3f;

    /// <summary>Degrees either way about each axis, and seconds there and back.</summary>
    [Export] public Vector3 Sway { get; set; }
    [Export] public float SwaySeconds { get; set; } = 4f;

    /// <summary>The way from the rest pose to where it is gone, metres, and seconds to get there. It grows in and
    /// shrinks away at the ends, over <see cref="DriftFade"/> of the time each.</summary>
    [Export] public Vector3 Drift { get; set; }
    [Export] public float DriftSeconds { get; set; } = 20f;
    [Export(PropertyHint.Range, "0.01,0.5,0.01")] public float DriftFade { get; set; } = 0.05f;

    /// <summary>The share of its width it loses at the weakest, and seconds between two of those.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float Thin { get; set; }
    [Export] public float ThinSeconds { get; set; } = 6f;

    /// <summary>Where in its cycles it starts, so two of a kind do not move together.</summary>
    [Export(PropertyHint.Range, "0,1,0.01")] public float Phase { get; set; }

    private Transform3D _rest;
    private double _clock;

    public override void _Ready() => _rest = Transform;

    public override void _Process(double delta)
    {
        _clock += delta;
        var at = _rest.Origin + Vector3.Up * (Bob * Wave(BobSeconds));
        // The axes run at slightly different speeds, so the path never repeats exactly.
        var turn = new Vector3(Sway.X * Wave(SwaySeconds), Sway.Y * Wave(SwaySeconds * 1.37f), Sway.Z * Wave(SwaySeconds * 0.83f));
        var size = Vector3.One;
        if (Drift != Vector3.Zero && DriftSeconds > 0f)
        {
            float gone = (float)Mathf.PosMod(_clock / DriftSeconds + Phase, 1.0);
            at += Drift * gone;
            size *= Mathf.Clamp(Mathf.Min(gone, 1f - gone) / DriftFade, 0.001f, 1f);
        }
        if (Thin > 0f)
        {
            float width = 1f - Thin * (0.5f + 0.5f * Wave(ThinSeconds) * Wave(ThinSeconds * 2.3f));
            size *= new Vector3(width, 1f, width);
        }
        var degrees = Mathf.DegToRad(1f);
        Transform = new Transform3D(_rest.Basis * Basis.FromEuler(turn * degrees) * Basis.FromScale(size), at);
    }

    private float Wave(float seconds) =>
        seconds <= 0f ? 0f : (float)Mathf.Sin((_clock / seconds + Phase) * Mathf.Tau);
}
