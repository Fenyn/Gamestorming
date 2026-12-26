using System;
using Godot;

namespace Ungilded.Combat;

/// <summary>
/// Raises its children for a flying unit and sinks them for a burrowed or swimming one. Knows nothing about
/// characters: it is told an altitude in feet and reports the height it moved to through
/// <see cref="LiftChanged"/>, every frame of a tween, so the owner can keep ground markers in step.
/// </summary>
public partial class AltitudeLift : Node3D
{
    /// <summary>Metres of lift per foot of altitude: 5 ft = one 1 m tile.</summary>
    [Export] public float MetresPerFoot { get; set; } = 0.2f;

    /// <summary>How far the body sinks while burrowed, metres. The owner sets it from the body height.</summary>
    [Export] public float BurrowDepthMetres { get; set; } = 0.8f;

    /// <summary>The lift in metres, negative while burrowed.</summary>
    public event Action<float>? LiftChanged;

    /// <summary>The altitude last shown, in feet.</summary>
    public int AltitudeFeet { get; private set; }

    /// <summary>How far the body stands in water at altitude 0, in metres.</summary>
    public float WaterMetres { get; private set; }

    /// <summary>The current lift in metres (mid-tween included).</summary>
    public float Metres { get; private set; }

    private Tween? _tween;

    /// <summary>Move to <paramref name="altitudeFeet"/> over <paramref name="seconds"/>; 0 snaps.
    /// At altitude 0 the body sinks <paramref name="waterMetres"/>.</summary>
    public void Show(int altitudeFeet, float seconds, float waterMetres = 0f)
    {
        WaterMetres = waterMetres;
        AltitudeFeet = altitudeFeet;
        float target = altitudeFeet > 0 ? altitudeFeet * MetresPerFoot : altitudeFeet < 0 ? -BurrowDepthMetres : -waterMetres;
        _tween?.Kill();
        _tween = null;
        if (seconds <= 0f || !IsInsideTree() || Mathf.IsEqualApprox(target, Metres)) { Apply(target); return; }
        _tween = CreateTween();
        _tween.TweenMethod(Callable.From<float>(Apply), Metres, target, seconds);
    }

    private void Apply(float metres)
    {
        Metres = metres;
        Position = new Vector3(0f, metres, 0f);
        LiftChanged?.Invoke(metres);
    }
}
