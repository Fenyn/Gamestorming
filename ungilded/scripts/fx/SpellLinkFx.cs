using Godot;

namespace Ungilded.Fx;

/// <summary>A generated unit-length effect stretched between two committed cast endpoints.</summary>
public partial class SpellLinkFx : OneShotFx
{
    [Export] public Node3D Beam { get; set; } = null!;
    [Export] public AnimationPlayer Animation { get; set; } = null!;
    public Vector3 EndOffset { get; set; }

    protected override void Build(Tween tween)
    {
        float length = EndOffset.Length();
        if (length < 0.001f) { Hide(); tween.TweenInterval(Lifetime); return; }
        var forward = EndOffset / length;
        var reference = Mathf.Abs(forward.Dot(Vector3.Up)) > 0.95f ? Vector3.Right : Vector3.Up;
        var right = reference.Cross(forward).Normalized();
        Beam.Basis = new Basis(right * FxScale, forward.Cross(right) * FxScale, forward * length);
        Animation.Play("play");
        tween.TweenInterval(Lifetime);
    }
}
