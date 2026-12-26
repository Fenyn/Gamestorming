using System;
using Godot;
using Ungilded.Data;
using Ungilded.Story.Cutscene;

namespace Ungilded.World;

/// <summary>
/// A wild animal in a map's details scene. It feeds until the party's leader walks within <see cref="LookUpMetres"/>, watches,
/// and at <see cref="FleeMetres"/> goes to the one of <see cref="Refuges"/> that leads away from the leader (ShyAnimal.Flight.cs).
/// Then it is gone until the party leaves the map and comes back (ShyAnimal.Note.cs). While a story scene holds the party it
/// takes no notice of anyone. A leader who comes on fast cuts the watching short. It moves by the travel its art was drawn for (<see cref="Travel"/>), so its feet stay in place.
/// </summary>
public partial class ShyAnimal : Area3D
{
    [Export] public PackedScene? ActorScene { get; set; }
    [Export] public EnemySpriteDefinition? Definition { get; set; }
    [Export] public FieldCreatureLook? Look { get; set; }

    /// <summary>For each clip "ms", the time of each picture, and "dx", the pixels it has moved on since the picture before.
    /// "dy", for one that flies or leaps, is the pixels it has risen since then. "_about" may list the
    /// pictures at which one clip can pass to another, as "stand to take_off".</summary>
    [Export] public Json? Travel { get; set; }

    /// <summary>The way it faces while it feeds: x along world X, y along world Z.</summary>
    [Export] public Vector2 Facing { get; set; } = Vector2.Right;

    /// <summary>The picture of <see cref="FeedClip"/> it starts on, so that two of a kind do not move as one.</summary>
    [Export] public int StartFrame { get; set; }

    /// <summary>Where it can go. A marker under one of them is the next point of that way, so that it can go round something.</summary>
    [Export] public Marker3D[] Refuges { get; set; } = Array.Empty<Marker3D>();

    /// <summary>Makes them one group: when one goes the others go, each <see cref="FollowSeconds"/> later and the same way.</summary>
    [Export] public ShyAnimal? Follows { get; set; }
    [Export] public float FollowSeconds { get; set; } = 0.3f;

    [Export] public float LookUpMetres { get; set; } = 6.5f;
    [Export] public float FleeMetres { get; set; } = 4.5f;

    /// <summary>Metres past <see cref="LookUpMetres"/> at which it feeds again.</summary>
    [Export] public float CalmMetres { get; set; } = 1.5f;

    [Export] public float FadeSeconds { get; set; } = 0.3f;

    /// <summary>Metres of the dark patch under its body, along the body and across, and the share it loses for each metre the
    /// feet are off the ground.</summary>
    [Export] public Vector2 ShadowSize { get; set; } = new(1f, 0.5f);
    [Export] public float ShadowShrink { get; set; } = 1f;

    /// <summary>It climbs away over the refuge and is gone once it is out of the picture, or <see cref="HighMetres"/> up.</summary>
    [Export] public bool Flies { get; set; }
    [Export] public float HighMetres { get; set; } = 5.5f;

    /// <summary>It goes in whole leaps of <see cref="FleeClip"/> and is gone where the last one comes down on the refuge.</summary>
    [Export] public bool Leaps { get; set; }

    /// <summary>Metres up at which the dark patch of one that flies or leaps is gone. Its cast shadow goes on alone.</summary>
    [Export] public float ShadowHighMetres { get; set; } = 0.5f;

    /// <summary>It rests on water, and has no shadow until it flies.</summary>
    [Export] public bool OnWater { get; set; }

    /// <summary>Spreads on the water where one leaves it, or where a leap comes down in it.</summary>
    [Export] public PackedScene? RingScene { get; set; }

    /// <summary>What the water does behind one that swims: its -X is behind. Gone once it leaves.</summary>
    [Export] public MeshInstance3D? Waterline { get; set; }

    /// <summary>It stands stock-still while it watches.</summary>
    [Export] public bool Freezes { get; set; }

    /// <summary>The most it waits for a picture at which its clip can pass to the next one.</summary>
    [Export] public float PassSeconds { get; set; } = 0.2f;

    /// <summary>The length of the line it moves on to and fro while it feeds. 0: it keeps its place.</summary>
    [Export] public float PatchMetres { get; set; }

    /// <summary>Played once every <see cref="StrollSeconds"/> to move on. Empty: it moves by <see cref="FeedClip"/>.</summary>
    [Export] public StringName StrollClip { get; set; } = "";
    [Export] public float StrollSeconds { get; set; } = 6f;

    /// <summary>The most the floor changes between two pictures. A tile with a tree on it counts as higher, and it runs in there.</summary>
    [Export] public float StepMetres { get; set; } = 0.3f;

    /// <summary>Heard once for a group: as the first one goes, and as the first one is gone.</summary>
    [Export] public string FleeSound { get; set; } = "rustle";
    [Export] public string GoneSound { get; set; } = "";
    [Export] public float FleeSoundDb { get; set; }

    /// <summary>Art without <see cref="LookUpClip"/> watches at once, and art without <see cref="StartClip"/> goes at once.</summary>
    [Export] public StringName FeedClip { get; set; } = "graze";
    [Export] public StringName LookUpClip { get; set; } = "look_up";
    [Export] public StringName WatchClip { get; set; } = "look_up_hold";
    [Export] public StringName StartClip { get; set; } = "push_off";
    [Export] public StringName FleeClip { get; set; } = "bound";

    private enum State { Feed, LookUp, Watch, LookDown, Start, Flee, Gone }

    private State _state;
    private CutsceneActor? _actor;
    private PartyWalker? _leader;
    private FieldGround? _ground;
    private float _followed, _rest, _strayed, _waited;

    public override void _Ready()
    {
        GetNode<CollisionShape3D>("%Reach").Shape = new SphereShape3D { Radius = LookUpMetres + CalmMetres };
        BodyEntered += body => _leader = body as PartyWalker ?? _leader;
        BodyExited += body => { if (body == _leader) _leader = null; };
        if (GoneThisVisit())
        {
            _state = State.Gone;
            Visible = false;
            return;
        }
        if (ActorScene == null) return;
        _actor = CutsceneActor.Spawn(ActorScene, "Animal", Definition);
        AddChild(_actor);
        _actor.Place(Vector2I.Zero, Vector3.Zero, Facing);
        Look?.Apply(_actor);
        _actor.SetShadow(1f, 0f);
        // The pull is for creatures behind low walls. Away from the middle of the screen it moves the art off its shadow.
        _actor.SetDepthPull(0f);
        _shadow = GetNode<Decal>("%Shadow");
        _shadowAlpha = _shadow.Modulate.A;
        ShadeGround(0f, 1f);
        _level = GlobalPosition.Y;
        TurnWaterline();
        if (OnWater) _actor.Sprite.CastShadow = GeometryInstance3D.ShadowCastingSetting.Off;
        foreach (var clip in new[] { StartClip, FleeClip })
            for (int i = 0; i < _actor.Sprite.PicturesIn(clip); i++) _lifts[(clip, i)] = Lift(_actor.Sprite.Pictures!.GetFrameTexture(clip, i));
        _actor.Sprite.HoldPose(FeedClip, stays: false, StartFrame);
    }

    public override void _Process(double delta)
    {
        if (_actor == null || _state == State.Gone) return;
        if (_state >= State.Start) Run((float)delta);
        else if (!Startled((float)delta)) Notice((float)delta);
        else if (MayPass(_actor.Sprite.PicturesIn(StartClip) > 0 ? StartClip : FleeClip, (float)delta)) Flee();
    }

    private float LeaderMetres => _leader == null ? float.MaxValue : Flat(_leader.GlobalPosition - GlobalPosition).Length();

    /// <summary>The leader is near enough, or another of its group has gone.</summary>
    private bool Startled(float delta)
    {
        if (Alarm != null && (_followed += delta) >= FollowSeconds) return true;
        return _state is State.LookUp or State.Watch && _leader is { Frozen: false } && LeaderMetres <= FleeMetres;
    }

    private void Notice(float delta)
    {
        var sprite = _actor!.Sprite;
        bool looksUp = sprite.PicturesIn(LookUpClip) > 0;
        switch (_state)
        {
            case State.Feed when _leader is { Frozen: false, IsMoving: true } && LeaderMetres <= LookUpMetres || Alarm != null:
                if (!MayPass(looksUp ? LookUpClip : WatchClip, delta)) break;
                if (looksUp) Show(State.LookUp, LookUpClip);
                else Show(State.Watch, WatchClip);
                break;
            case State.Feed:
                Stroll(delta);
                break;
            case State.LookUp when sprite.ClipOver:
                Show(State.Watch, WatchClip);
                break;
            case State.Watch:
                if (Freezes && sprite.DrawnClip == WatchClip && !sprite.ClipOver && CanPass(StartClip)) sprite.HoldPose(WatchClip, stays: true, sprite.DrawnFrame, still: true);
                if (_leader != null) break;
                if (looksUp) sprite.RewindPose(LookUpClip);
                _state = State.LookDown;
                break;
            case State.LookDown when sprite.ClipOver || !looksUp:
                Show(State.Feed, FeedClip);
                // A clip that stands still goes on from where it stands.
                if (!looksUp) sprite.HoldPose(FeedClip, stays: true, Mathf.Max(1, sprite.DrawnFrame));
                break;
        }
    }

    /// <summary>Move on along its line while it feeds, and turn at the ends.</summary>
    private void Stroll(float delta)
    {
        if (PatchMetres <= 0f) return;
        var sprite = _actor!.Sprite;
        if (StrollClip.IsEmpty) TurnAtEnd();
        else if (sprite.DrawnClip != StrollClip)
        {
            if ((_rest += delta) < StrollSeconds || !CanPass(StrollClip)) return;
            _rest = 0f;
            TurnAtEnd();
            sprite.HoldPose(StrollClip, stays: true);
        }
        else if ((_rest += delta) >= sprite.ClipSeconds(StrollClip) && CanPass(FeedClip))
        {
            _rest = 0f;
            sprite.HoldPose(FeedClip, stays: true);
            return;
        }
        float step = Pace(sprite.DrawnClip ?? "", sprite.DrawnFrame, "dx") * delta;
        _strayed += step;
        GlobalPosition += new Vector3(Facing.X, 0f, Facing.Y).Normalized() * step;
    }

    private void TurnAtEnd()
    {
        if (_strayed < PatchMetres * 0.5f) return;
        _strayed = -_strayed;
        Facing = -Facing;
        _actor!.Face(Facing);
        TurnWaterline();
    }

    private void TurnWaterline()
    {
        if (Waterline != null) Waterline.Rotation = Vector3.Up * (Facing.X < 0f ? Mathf.Pi : 0f);
    }

    /// <summary>The picture now drawn passes to <paramref name="next"/> without a jump, or nothing is said about it.</summary>
    private bool CanPass(StringName next)
    {
        if (Travel?.Data.AsGodotDictionary() is not { } clips || !clips.TryGetValue("_about", out var about)
            || !about.AsGodotDictionary().TryGetValue("start_next_from", out var passes)
            || !passes.AsGodotDictionary().TryGetValue($"{_actor!.Sprite.DrawnClip} to {next}", out var pictures)) return true;
        return System.Array.IndexOf(pictures.AsInt32Array(), _actor.Sprite.DrawnFrame + 1) >= 0;
    }

    private bool MayPass(StringName next, float delta)
    {
        if (!CanPass(next) && (_waited += delta) < PassSeconds) return false;
        _waited = 0f;
        return true;
    }

    private void Show(State state, StringName clip)
    {
        _state = state;
        _ground = _leader?.Ground ?? Alarm?._ground ?? _ground;
        _actor!.Sprite.HoldPose(clip, stays: true);
    }

    private static Vector3 Flat(Vector3 v) => v with { Y = 0f };
}
