using System.Collections.Generic;
using Godot;

namespace Ungilded.Fx;

/// <summary>Owns a script-free stock scene's emission and lifetime. Node paths come from the builder.</summary>
public partial class StockSpellFx : OneShotFx
{
    [Export] public string Family { get; set; } = "";
    [Export] public float SourceScale { get; set; } = 1f;
    [Export] public float EmissionSeconds { get; set; } = 0.15f;
    [Export] public Node3D Effect { get; set; } = null!;
    [Export] public Node3D? GroundAnchor { get; set; }
    [Export] public bool FaceCamera { get; set; }
    [Export] public Godot.Collections.Array<NodePath> Emitters { get; set; } = new();
    [Export] public Godot.Collections.Array<NodePath> TimelineEmitters { get; set; } = new();
    [Export] public Godot.Collections.Array<NodePath> Animations { get; set; } = new();
    [Export] public Godot.Collections.Array<NodePath> Draws { get; set; } = new();
    [Export] public Godot.Collections.Array<NodePath> Lights { get; set; } = new();
    [Export] public Godot.Collections.Array<NodePath> Decals { get; set; } = new();

    public string SpellId { get; set; } = "";
    public float Power { get; set; } = 1f;
    public Vector3 GroundPosition { get; set; }
    public float CastYaw { get; set; }
    private readonly List<GpuParticles3D> _loops = new();

    protected override void Build(Tween tween)
    {
        Effect.Scale *= SourceScale * FxScale;
        if (!FaceCamera) Effect.RotateY(CastYaw);
        if (FaceCamera && GetViewport().GetCamera3D() is { } camera)
            Effect.Quaternion = camera.GlobalBasis.GetRotationQuaternion();
        if (GroundAnchor != null)
            GroundAnchor.Transform = Effect.Transform.AffineInverse() * new Transform3D(
                new Basis(Vector3.Up, CastYaw).Scaled(Vector3.One * SourceScale * FxScale), GroundPosition - Position);
        foreach (var path in Lights) GetNode<Light3D>(path).LightEnergy *= Power;
        foreach (var path in Emitters)
        {
            var emitter = GetNode<GpuParticles3D>(path);
            if (!emitter.OneShot) _loops.Add(emitter);
            emitter.Restart();
            emitter.Emitting = true;
        }
        foreach (var path in Animations)
        {
            var player = GetNode<AnimationPlayer>(path);
            foreach (string animation in player.GetAnimationList())
                if (animation != "RESET") { player.Play(animation); break; }
        }
        float fade = Mathf.Min(0.35f, Lifetime);
        foreach (var path in Draws)
            tween.TweenProperty(GetNode<GeometryInstance3D>(path), "transparency", 1f, fade).SetDelay(Lifetime - fade);
        foreach (var path in Lights)
            tween.TweenProperty(GetNode<Light3D>(path), "light_energy", 0f, fade).SetDelay(Lifetime - fade);
        foreach (var path in Decals)
        {
            var decal = GetNode<Decal>(path);
            var color = decal.Modulate; color.A = 0;
            tween.TweenProperty(decal, "modulate", color, fade).SetDelay(Lifetime - fade);
        }
        tween.TweenCallback(Callable.From(StopEmission)).SetDelay(Mathf.Min(EmissionSeconds, Lifetime));
        tween.TweenInterval(Lifetime);
    }

    private void StopEmission()
    {
        foreach (var emitter in _loops)
            if (GodotObject.IsInstanceValid(emitter)) emitter.Emitting = false;
    }
}
