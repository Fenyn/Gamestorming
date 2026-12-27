using Godot;

namespace Ungilded.Living;

/// <summary>A moth that comes out of the dark now and then, turns about a candle for a while and leaves. The node stands at the flame.</summary>
public partial class CandleMoth : Node3D
{
    [Export] public RoomAir Air { get; set; } = null!;
    [Export] public Sprite3D Body { get; set; } = null!;

    /// <summary>Shortest and longest wait between two visits, before the first, and length of a visit, in seconds.</summary>
    [Export] public Vector2 Wait { get; set; } = new(28f, 60f);
    [Export] public Vector2 FirstWait { get; set; } = new(9f, 20f);
    [Export] public Vector2 Stay { get; set; } = new(9f, 15f);

    /// <summary>Where it comes from, and where it leaves to.</summary>
    [Export] public Vector3 ComesFrom { get; set; } = new(-0.9f, 0.7f, 0.7f);
    [Export] public Vector3 LeavesTo { get; set; } = new(-0.5f, 1.1f, 0.5f);

    /// <summary>Nearest and farthest it turns about the flame, in metres.</summary>
    [Export] public Vector2 Rounds { get; set; } = new(0.09f, 0.2f);

    /// <summary>Metres from the flame at which it is lost in the dark.</summary>
    [Export] public float LitReach { get; set; } = 0.75f;

    private const float WingBeats = 13f, FlightSeconds = 2.2f;
    private readonly RandomNumberGenerator _rng = new();
    private float _starts, _stay, _phase;

    /// <summary>The clock at which the visit now under way, or the next one, starts.</summary>
    public float Starts => _starts;

    public override void _Ready() => Plan(FirstWait);

    private void Plan(Vector2 wait)
    {
        _starts = Air.Clock + _rng.RandfRange(wait.X, wait.Y);
        _stay = _rng.RandfRange(Stay.X, Stay.Y);
        _phase = _rng.RandfRange(0f, Mathf.Tau);
        // Clear and not hidden: its first visit then has no shader to build.
        (Body.Visible, Body.Modulate) = (true, Colors.Transparent);
    }

    public override void _Process(double delta)
    {
        float t = Air.Clock - _starts;
        if (t < 0f) return;
        if (t > _stay)
        {
            Plan(Wait);
            return;
        }
        var at = Ring(t);
        at = ComesFrom.Lerp(at, Mathf.SmoothStep(0f, FlightSeconds, t));
        at = at.Lerp(LeavesTo, Mathf.SmoothStep(_stay - FlightSeconds, _stay, t));
        float lit = Mathf.Clamp(1f - at.Length() / LitReach, 0f, 1f);
        Body.Position = at;
        Body.Modulate = new Color(lit, lit * 0.94f, lit * 0.86f, Mathf.SmoothStep(0.02f, 0.25f, lit));
        Body.Frame = Mathf.PosMod((int)(t * WingBeats), Body.Hframes);
    }

    /// <summary>Uneven rounds: the ring swells, tips and hurries, and the moth jerks about on it.</summary>
    private Vector3 Ring(float t)
    {
        float turn = _phase + t * 2.7f + 0.9f * Mathf.Sin(t * 1.3f + _phase);
        float wide = Mathf.Lerp(Rounds.X, Rounds.Y, 0.5f + 0.5f * Mathf.Sin(t * 0.83f + _phase * 2f));
        float lift = 0.05f + 0.06f * Mathf.Sin(t * 1.9f + _phase) + 0.02f * Mathf.Sin(t * 7.1f);
        return new Vector3(Mathf.Cos(turn) * wide + 0.015f * Mathf.Sin(t * 9.7f), lift, Mathf.Sin(turn) * wide * 0.8f);
    }
}
