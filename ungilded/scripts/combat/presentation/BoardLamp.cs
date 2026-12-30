using Godot;

namespace Ungilded.Combat;

/// <summary>One lamp of <see cref="BoardLightView"/>. It fades out just past the edge of the rules' dim radius. The figures take a
/// weaker share of it, so whoever carries it does not burn out.</summary>
public partial class BoardLamp : OmniLight3D
{
    [Export] public OmniLight3D Figures { get; set; } = null!;
    /// <summary>Height over the ground, metres: this much at least, and this share of the reach for a wide light.</summary>
    [Export] public float Lift { get; set; } = 1.5f;
    [Export] public float LiftShare { get; set; } = 0.25f;
    /// <summary>Where the lamp ends, as a share of the slant from it to the edge. A lamp that ended on the edge would leave the last squares dark.</summary>
    [Export] public float Spill { get; set; } = 1.2f;
    [Export] public float FadeInSeconds { get; set; } = 0.35f;
    [Export] public float FadeOutSeconds { get; set; } = 0.6f;

    /// <summary>Share of the lamp for a light that gives only dim light.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float DimShare { get; set; } = 0.45f;

    public float Bright { get; private set; }
    public float Reach { get; private set; }
    public bool Leaving { get; private set; }

    private float _energy, _figures, _level;

    public void Begin(Color tint)
    {
        LightColor = Figures.LightColor = tint;
        (_energy, _figures) = (LightEnergy, Figures.LightEnergy);
        LightEnergy = Figures.LightEnergy = 0;
    }

    public void Follow(Vector3 ground, float bright, float reach, bool shadow, float delta)
    {
        Leaving = false;
        (Bright, Reach) = (bright, reach);
        float lift = Mathf.Max(Lift, reach * LiftShare);
        GlobalPosition = ground + Vector3.Up * lift;
        // Setting the range, even to the same value, draws the lamp's shadows again.
        float range = new Vector2(reach, lift).Length() * Spill;
        if (!Mathf.IsEqualApprox(OmniRange, range)) OmniRange = Figures.OmniRange = range;
        if (ShadowEnabled != shadow) ShadowEnabled = shadow;
        Fade(1, delta / FadeInSeconds);
    }

    /// <summary>True once the lamp is out.</summary>
    public bool FadeOut(float delta)
    {
        Leaving = true;
        Fade(0, delta / FadeOutSeconds);
        return _level <= 0;
    }

    private void Fade(float to, float step)
    {
        _level = Mathf.MoveToward(_level, to, step);
        float share = Bright > 0 ? _level : _level * DimShare;
        LightEnergy = _energy * share * FighterPop.LampShare;
        Figures.LightEnergy = _figures * share;
    }
}
