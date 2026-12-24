using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Data;
using Ungilded.Story.Cutscene;

namespace Ungilded.World;

/// <summary>
/// The rats of a swarm before it is one creature. <see cref="Build"/> hides them under the grates.
/// <see cref="Run"/> sends them out one after another to places spread over the swarm's space, around this
/// node. When the last one stands, the host shows the swarm and frees this node.
/// </summary>
public partial class SwarmGather : Node3D
{
    [Export] public PackedScene? ActorScene { get; set; }
    [Export] public FieldCreatureLook? Look { get; set; }
    [Export] public Godot.Collections.Array<EnemySpriteDefinition> Rats { get; set; } = new();
    [Export] public int Count { get; set; } = 27;

    /// <summary>Metres from the middle to the outermost rat.</summary>
    [Export] public float Radius { get; set; } = 0.95f;

    /// <summary>Seconds before the first rat shows, while the camera turns to the grates.</summary>
    [Export] public float LeadSeconds { get; set; } = 0.5f;

    /// <summary>Seconds between two rats out of one grate.</summary>
    [Export] public float StaggerSeconds { get; set; } = 0.1f;

    [Export] public float ClimbSeconds { get; set; } = 0.15f;

    /// <summary>Metres under the floor a rat starts from.</summary>
    [Export] public float ClimbDepth { get; set; } = 0.4f;

    [Export] public float SecondsPerMetre { get; set; } = 0.18f;

    /// <summary>A rat's ground shadow as a share of a one-tile creature's.</summary>
    [Export] public float ShadowScale { get; set; } = 0.4f;

    [Export(PropertyHint.Range, "0,1,0.05")] public float ShadowAlpha { get; set; } = 0.5f;

    /// <summary>Metres between the floor samples along a run.</summary>
    private const float RouteSpacing = 0.02f;

    /// <summary>Share of the way between two corners tried for a run that bends.</summary>
    private const float CornerStep = 0.1f;

    /// <summary>The turn between two places, in radians, that spreads them evenly over a disc.</summary>
    private const float GoldenAngle = 2.39996f;

    public IReadOnlyList<CutsceneActor> Runners => _runners;

    private readonly List<CutsceneActor> _runners = new();
    private Func<Vector3, bool> _isOpen = _ => true;
    private IReadOnlyList<Vector3> _grates = Array.Empty<Vector3>();

    /// <summary>Hide the rats under <paramref name="grates"/>, given from this node. They run over
    /// points <paramref name="isOpen"/> holds for.</summary>
    public void Build(IReadOnlyList<Vector3> grates, Func<Vector3, bool> isOpen)
    {
        _grates = grates;
        _isOpen = isOpen;
        if (ActorScene == null || Rats.Count == 0) return;
        for (int i = 0; i < Count; i++)
        {
            var rat = CutsceneActor.Spawn(ActorScene, $"Rat{i + 1}", Rats[i / grates.Count % Rats.Count]);
            rat.ShadeInDark = true;
            AddChild(rat);
            Look?.Apply(rat);
            rat.SetShadow(ShadowScale, ShadowAlpha);
            rat.Position = From(i) + Vector3.Down * ClimbDepth;
            _runners.Add(rat);
        }
    }

    private Vector3 From(int i) => _grates[i % _grates.Count];

    /// <summary>The first rats out take the outer places, so the later ones fill the middle.</summary>
    private Vector3 Place(int i)
    {
        float far = Radius * Mathf.Sqrt((_runners.Count - i - 0.5f) / _runners.Count);
        return new Vector3(Mathf.Cos(i * GoldenAngle), 0f, Mathf.Sin(i * GoldenAngle)) * far;
    }

    /// <summary>The points a rat runs through: straight to its place, or round a corner when the straight
    /// line leaves the floor.</summary>
    private Vector3[] Route(Vector3 from, Vector3 to)
    {
        if (Clear(from, to)) return [to];
        for (float along = 0f; along < 1f; along += CornerStep)
            foreach (var corner in new[] { new Vector3(Mathf.Lerp(to.X, from.X, along), from.Y, from.Z), new Vector3(from.X, from.Y, Mathf.Lerp(to.Z, from.Z, along)) })
                if (Clear(from, corner) && Clear(corner, to)) return [corner, to];
        return [to];
    }

    private bool Clear(Vector3 from, Vector3 to)
    {
        int samples = Mathf.CeilToInt(from.DistanceTo(to) / RouteSpacing);
        return Enumerable.Range(0, samples + 1).All(i => _isOpen(from.Lerp(to, i / (float)Mathf.Max(samples, 1))));
    }

    /// <summary>Send every rat out. The task ends when all stand, or when the node leaves the tree.</summary>
    public async Task Run()
    {
        if (_runners.Count == 0) return;
        var done = new TaskCompletionSource();
        int running = _runners.Count;
        for (int i = 0; i < _runners.Count; i++)
        {
            var rat = _runners[i];
            Vector3 from = From(i), to = Place(i);
            var route = Route(from, to);
            var tween = CreateTween();
            tween.TweenInterval(LeadSeconds + i / _grates.Count * StaggerSeconds);
            tween.TweenCallback(Callable.From(() => { rat.Visible = true; }));
            tween.TweenProperty(rat, "position", from, ClimbSeconds);
            var at = from;
            foreach (var point in route)
            {
                var way = new Vector2(point.X - at.X, point.Z - at.Z);
                tween.TweenCallback(Callable.From(() => rat.Face(way)));
                tween.TweenProperty(rat, "position", point, way.Length() * SecondsPerMetre);
                at = point;
            }
            tween.Finished += () => { if (--running == 0) done.TrySetResult(); };
        }
        void Left() => done.TrySetResult();
        TreeExiting += Left;
        await done.Task;
        TreeExiting -= Left;
    }
}
