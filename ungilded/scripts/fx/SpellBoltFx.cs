using Godot;

namespace Ungilded.Fx;

/// <summary>Flies one or more generated heads between two points; their trails stay in the world behind them.</summary>
public partial class SpellBoltFx : OneShotFx
{
    [Export] public Godot.Collections.Array<NodePath> Heads { get; set; } = new();
    [Export] public AnimationPlayer Animation { get; set; } = null!;
    /// <summary>A single straight throw. Otherwise the heads fan out and close on the target.</summary>
    [Export] public bool Straight { get; set; } = true;
    [Export] public float MetresPerSecond { get; set; } = 17f;
    [Export] public float MinSeconds { get; set; } = 0.16f;
    [Export] public float MaxSeconds { get; set; } = 0.5f;
    [Export] public float HeadGapSeconds { get; set; } = 0.08f;
    [Export] public float TrailSeconds { get; set; } = 0.55f;

    [Export] public float TailMetres { get; set; } = 1.9f;

    public Vector3 EndOffset { get; set; }
    /// <summary>How many heads fly. The rest are removed.</summary>
    public int Count { get; set; } = 1;

    /// <summary>Seconds from release to the first arrival.</summary>
    public float FlightSeconds => Mathf.Clamp(EndOffset.Length() / MetresPerSecond, MinSeconds, MaxSeconds);

    /// <summary>Seconds from release to the last arrival, where the main impact plays.</summary>
    public float ArrivalSeconds => FlightSeconds + (Mathf.Clamp(Count, 1, Mathf.Max(1, Heads.Count)) - 1) * HeadGapSeconds;
    /// <summary>Raised for each head that lands before the last one.</summary>
    public event System.Action? EarlyHit;

    protected override void Build(Tween tween)
    {
        var forward = EndOffset.LengthSquared() > 0.0001f ? EndOffset.Normalized() : Vector3.Forward;
        var side = forward.Cross(Vector3.Up).Normalized();
        float reach = EndOffset.Length();
        Animation.Play("play");
        for (int index = 0; index < Heads.Count; index++)
        {
            var head = GetNode<Node3D>(Heads[index]);
            if (index >= Mathf.Max(1, Count)) { head.QueueFree(); continue; }
            bool last = index == Mathf.Clamp(Count, 1, Heads.Count) - 1;
            var tail = head.GetNodeOrNull<Node3D>(head.Name + "Tail");
            float spread = index - (Mathf.Min(Count, Heads.Count) - 1) * 0.5f;
            var bow = Straight ? Vector3.Up * reach * 0.06f
                : side * spread * reach * 0.2f + Vector3.Up * reach * (0.16f - 0.04f * Mathf.Abs(spread));
            void Fly(float t)
            {
                head.Position = EndOffset * t + bow * Mathf.Sin(t * Mathf.Pi);
                // The streak grows out of the hand instead of starting behind the caster.
                if (tail != null) tail.Scale = new Vector3(1, 1, Mathf.Clamp(t * reach / TailMetres, 0.02f, 1));
                var heading = EndOffset + bow * Mathf.Pi * Mathf.Cos(t * Mathf.Pi);
                if (heading.Normalized() is { } along && Mathf.Abs(along.Y) < 0.99f) head.Basis = Basis.LookingAt(along);
            }
            // A head that waits its turn already points the way it will go.
            Fly(0);
            tween.TweenMethod(Callable.From((float t) => Fly(t)),
                0f, 1f, FlightSeconds).SetDelay(index * HeadGapSeconds).SetTrans(Tween.TransitionType.Quad).SetEase(Tween.EaseType.In);
            tween.TweenCallback(Callable.From(() => { Land(head); if (!last) EarlyHit?.Invoke(); })).SetDelay(index * HeadGapSeconds + FlightSeconds);
        }
        tween.TweenInterval(FlightSeconds + Heads.Count * HeadGapSeconds + TrailSeconds);
    }

    private static void Land(Node3D head)
    {
        foreach (var child in head.GetChildren())
        {
            if (child is GpuParticles3D trail) trail.Emitting = false;
            else if (child is Node3D body) body.Hide();
        }
    }
}
