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

    [ExportGroup("Weight")]
    /// <summary>Camera shakes as (seconds, trauma). The first belongs to the contact.</summary>
    [Export] public Godot.Collections.Array<Vector2> Beats { get; set; } = new();
    /// <summary>The effect almost stops for this long just after contact.</summary>
    [Export] public float HoldSeconds { get; set; }
    /// <summary>Metres the struck creature is pushed before it springs back. 0 for a boon.</summary>
    [Export] public float Shove { get; set; }
    /// <summary>Colour thrown on the creature. Transparent for none.</summary>
    [Export] public Color Flash { get; set; } = Colors.Transparent;
    [Export] public float FlashSeconds { get; set; } = 0.08f;
    /// <summary>How far the board darkens around the cast.</summary>
    [Export] public float Veil { get; set; }
    /// <summary>Drawn to be seen from the front, such as teeth and hands, so it turns with the camera and not with the blow.</summary>
    [Export] public bool TowardViewer { get; set; }
    /// <summary>Seconds the creature stays out of sight. 0 leaves it shown.</summary>
    [Export] public float Vanish { get; set; }

    /// <summary>Seconds after the effect starts that the hold begins, so the brightest frame is the one held.</summary>
    [Export] public float HoldAt { get; set; } = 0.05f;
    private const float HeldRate = 0.06f;
    /// <summary>The camera's turn on a fresh board, which such effects are drawn for.</summary>
    private const float DrawnFromYaw = Mathf.Pi / 4;
    public event System.Action<float>? Shaken;

    public string SpellId { get; set; } = "";
    public float Power { get; set; } = 1f;
    public Vector3 GroundPosition { get; set; }
    public float CastYaw { get; set; }
    /// <summary>How much longer than built a line runs. Nodes named Even keep their shape.</summary>
    public float Stretch { get; set; } = 1f;
    private readonly List<GpuParticles3D> _loops = new();

    protected override void Build(Tween tween)
    {
        foreach (var beat in Beats)
        {
            float trauma = beat.Y * Mathf.Min(1.4f, Mathf.Sqrt(Power));
            float at = beat.X <= HoldAt ? beat.X : beat.X + HoldSeconds;
            if (at <= 0) Callable.From(() => Shaken?.Invoke(trauma)).CallDeferred();
            else tween.TweenCallback(Callable.From(() => Shaken?.Invoke(trauma))).SetDelay(at);
        }
        if (HoldSeconds > 0)
        {
            Lifetime += HoldSeconds;
            tween.TweenCallback(Callable.From(() => SetRate(HeldRate))).SetDelay(HoldAt);
            tween.TweenCallback(Callable.From(() => SetRate(1))).SetDelay(HoldAt + HoldSeconds);
        }
        Effect.Scale *= SourceScale * FxScale;
        if (Stretch != 1f)
        {
            Effect.Scale *= new Vector3(1, 1, Stretch);
            foreach (var even in Effect.FindChildren("Even*", "Node3D", true, false)) ((Node3D)even).Scale = new Vector3(1, 1, 1 / Stretch);
        }
        if (!FaceCamera)
            Effect.RotateY(TowardViewer ? (GetViewport().GetCamera3D()?.GlobalRotation.Y ?? DrawnFromYaw) - DrawnFromYaw : CastYaw);
        if (FaceCamera && GetViewport().GetCamera3D() is { } camera)
            Effect.Quaternion = camera.GlobalBasis.GetRotationQuaternion();
        if (GroundAnchor != null)
            GroundAnchor.Transform = Effect.Transform.AffineInverse() * new Transform3D(
                new Basis(Vector3.Up, CastYaw).Scaled(Vector3.One * SourceScale * FxScale), GroundPosition - Position);
        StartAtOrigin();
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

    private void SetRate(float rate)
    {
        foreach (var path in Animations) GetNode<AnimationPlayer>(path).SpeedScale = rate;
        foreach (var path in Emitters) GetNode<GpuParticles3D>(path).SpeedScale = rate;
        foreach (var path in TimelineEmitters) GetNode<GpuParticles3D>(path).SpeedScale = rate;
    }

    private void StopEmission()
    {
        foreach (var emitter in _loops)
            if (GodotObject.IsInstanceValid(emitter)) emitter.Emitting = false;
    }
}
