using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;
using Ungilded.Data;
using Ungilded.Story.Cutscene;

namespace Ungilded.World;

/// <summary>
/// Someone on a map who belongs to one story beat: the stage cues of the beat's lines name them by <see cref="ActorId"/>.
/// They stand on this node. One that <see cref="Waits"/> is there before the beat; any other walks in from
/// <see cref="From"/> on its cue. Several may share an id and act together. Once the beat has played they are gone for good
/// (<see cref="FieldSegment"/> does not place them again).
/// </summary>
public partial class FieldFigure : Node3D
{
    [Export] public StringName ActorId { get; set; } = "";

    /// <summary>The beat id of the story spot whose lines they act in.</summary>
    [Export] public string Beat { get; set; } = "";
    [Export] public bool Waits { get; set; }
    [Export] public EnemySpriteDefinition? Definition { get; set; }
    [Export] public PackedScene? ActorScene { get; set; }
    [Export] public FieldCreatureLook? Look { get; set; }

    /// <summary>The way they face on this node: x along world X, y along world Z.</summary>
    [Export] public Vector2 Facing { get; set; } = Vector2.Left;

    /// <summary>Where one that arrives comes from. Null: they show on the spot.</summary>
    [Export] public Marker3D? From { get; set; }

    /// <summary>Seconds after the cue before they show.</summary>
    [Export] public float EnterDelay { get; set; }

    /// <summary>Seconds they take to come into sight, and metres between the floor samples of their walk.</summary>
    [Export] public float ShowSeconds { get; set; } = 0.5f;
    [Export] public float StepSpacing { get; set; } = 0.5f;

    /// <summary>Seconds one with a stop clip takes to get up to speed on the way in, and to slow down.</summary>
    [Export] public float EnterEases { get; set; } = 0.35f;

    /// <summary>Metres a second above which the way in is too short for that, and they walk up to their mark as others do.</summary>
    [Export] public float FastestEnter { get; set; } = 2.5f;

    /// <summary>Metres a second they walk in at, however long that takes them. 0: the time the cue gives decides.</summary>
    [Export] public float EnterSpeed { get; set; }

    /// <summary>The share of that speed they lose and gain again in every pair of steps.</summary>
    [Export(PropertyHint.Range, "0,0.9,0.05")] public float EnterHitch { get; set; }

    /// <summary>Their number in the fight after the beat (<see cref="Content.WaveFight.Start"/>), which begins where they have got to. -1: none.</summary>
    [Export] public int FightPlace { get; set; } = -1;

    /// <summary>The light they give off, which goes out with them.</summary>
    [Export] public Light3D? Light { get; set; }

    /// <summary>The dialogue camera takes them in.</summary>
    [Export] public bool InFrame { get; set; } = true;

    /// <summary>Metres from this node to the point that camera takes in. A point behind the figure keeps its head in the picture.</summary>
    [Export] public Vector3 FrameOffset { get; set; }

    public CutsceneActor? Actor { get; private set; }

    /// <summary>True once they have left, for the rest of the visit.</summary>
    public bool Gone { get; private set; }

    /// <summary>True while they are in sight or on their way in.</summary>
    public bool Present { get; private set; }

    /// <summary>The floor under a world point. The host sets it.</summary>
    public Func<Vector3, float>? HeightAt { get; set; }

    private Tween? _tween;

    public override void _Ready()
    {
        if (ActorScene == null) return;
        Actor = CutsceneActor.Spawn(ActorScene, ActorId, Definition);
        AddChild(Actor);
        Look?.Apply(Actor);
        if (!Waits) return;
        Actor.Place(Vector2I.Zero, Vector3.Zero, Facing);
        Present = true;
    }

    /// <summary>Come in from <see cref="From"/> and be on this node after <paramref name="seconds"/>.</summary>
    public void Enter(float seconds)
    {
        if (Actor is not { } actor || Present || Gone) return;
        Present = true;
        var steps = Steps();
        float pace = Mathf.Max(0.1f, seconds - EnterDelay) / Mathf.Max(0.01f, steps.Length > 0 ? Length(steps) : 1f);
        actor.Place(Vector2I.Zero, steps.Length > 0 ? steps[0].World : Vector3.Zero, Facing);
        actor.Sprite.SetUnseen(1f);
        Restart();
        _tween!.TweenInterval(EnterDelay);
        _tween.TweenCallback(Callable.From(() => { if (!Shamble(actor) && !WalkToStop(actor, seconds - EnterDelay)) actor.Walk(steps.Skip(1).ToList(), Facing, pace); }));
        _tween.TweenMethod(Callable.From<float>(actor.Sprite.SetUnseen), 1f, 0f, ShowSeconds);
    }

    /// <summary>The way in at <see cref="EnterSpeed"/>, with the stop clip after it where the art has one.</summary>
    private bool Shamble(CutsceneActor actor)
    {
        if (EnterSpeed <= 0f || From == null || Definition is not { EaseMoveSpeed: > 0f } art) return false;
        var (from, to) = (From.GlobalPosition, GlobalPosition);
        float metres = new Vector2(to.X - from.X, to.Z - from.Z).Length();
        float loop = BillboardSpriteAnimator.ClipSeconds(art.Frames, art.MoveAnimation) * art.EaseMoveSpeed;
        if (metres < 0.1f || loop <= 0f) return false;
        var pace = new WalkPace(metres, EnterSpeed, EnterEases) { Hitch = EnterHitch, Hitches = Mathf.RoundToInt(metres / loop) };
        GoEased(to, pace, Facing, "", art.EaseMoveSpeed, art.StopFrom, stays: false, keepFacing: false);
        if (!art.StopAnimation.IsEmpty) actor.Sprite.HoldPose(art.StopAnimation, stays: false);
        return true;
    }

    /// <summary>The way in for art with a stop clip: the walk ends on the picture the stop starts from, and both take
    /// <paramref name="seconds"/>. False for other art, or when there is no time for both.</summary>
    private bool WalkToStop(CutsceneActor actor, float seconds)
    {
        if (From == null || Definition is not { } art || !(BillboardSpriteAnimator.ClipSeconds(art.Frames, art.StopAnimation) is > 0f and var stop)) return false;
        var (from, to) = (From.GlobalPosition, GlobalPosition);
        float metres = new Vector2(to.X - from.X, to.Z - from.Z).Length();
        // The slow ends of the walk cost it this much time.
        float left = seconds - stop - new WalkPace(metres, 1f, EnterEases).Seconds + metres;
        if (metres < 0.1f || left < metres / Mathf.Max(0.1f, FastestEnter)) return false;
        GoEased(to, new WalkPace(metres, metres / left, EnterEases), Facing, "", art.EaseMoveSpeed, art.StopFrom, stays: false, keepFacing: false);
        actor.Sprite.HoldPose(art.StopAnimation, stays: false);
        return true;
    }

    public virtual void Face(Vector2 facing) => Actor?.Face(facing);

    public void Wear(EnemySpriteDefinition definition)
    {
        Definition = definition;
        Actor?.Wear(definition);
    }

    /// <summary>Fade out over <paramref name="seconds"/>, with their light.</summary>
    public void Leave(float seconds)
    {
        if (Actor is not { } actor || Gone) return;
        Gone = true;
        Present = false;
        Restart();
        _tween!.SetParallel();
        _tween.TweenMethod(Callable.From<float>(actor.Sprite.SetUnseen), 0f, 1f, seconds);
        if (Light != null) _tween.TweenProperty(Light, "light_energy", 0f, seconds);
        _tween.Chain().TweenCallback(Callable.From(() => { Visible = false; }));
    }

    private void Restart()
    {
        _tween?.Kill();
        _tween = CreateTween();
    }

    /// <summary>The way in, over the floor, in this node's own metres.</summary>
    private ActorStep[] Steps()
    {
        return From == null ? Array.Empty<ActorStep>() : StepsBetween(From.GlobalPosition, GlobalPosition);
    }

    private ActorStep[] StepsBetween(Vector3 from, Vector3 to)
    {
        int count = Mathf.Max(1, Mathf.CeilToInt(from.DistanceTo(to) / StepSpacing));
        var steps = new List<ActorStep>();
        for (int i = 0; i <= count; i++)
        {
            var at = from.Lerp(to, i / (float)count);
            if (HeightAt != null) at.Y = HeightAt(at);
            steps.Add(new ActorStep(Vector2I.Zero, ToLocal(at)));
        }
        return steps.ToArray();
    }

    private static float Length(ActorStep[] steps) => steps.Zip(steps.Skip(1), (a, b) => new Vector2(b.World.X - a.World.X, b.World.Z - a.World.Z).Length()).Sum();
}
