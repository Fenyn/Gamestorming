using Godot;
using Ungilded.Props;

namespace Ungilded.World;

/// <summary>The symbol on a room's wall as a scene's cues use it, and the shake of the ground as it wakes.</summary>
public partial class FieldSegment
{
    private SewerSigil? Sigil => (Stage.Look?.Dressing as SewerDressing)?.Sigil is { } sigil && IsInstanceValid(sigil) ? sigil : null;

    private Tween? _quake;

    public bool FillSigil(float share, float seconds)
    {
        if (Sigil is not { } sigil) return false;
        sigil.Fill(share, seconds);
        return true;
    }

    public bool Quake(float amplitude, float seconds)
    {
        var shake = Camera.Shake;
        float trauma = amplitude / shake.MaxOffset;
        _quake?.Kill();
        _quake = CreateTween();
        _quake.TweenMethod(Callable.From<float>(_ => shake.AddTrauma(Mathf.Max(0f, trauma - shake.Trauma))), 0f, 1f, seconds);
        return true;
    }
}
