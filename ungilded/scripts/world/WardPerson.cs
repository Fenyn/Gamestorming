using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Data;

namespace Ungilded.World;

/// <summary>
/// Someone on a map whom the player can talk to again and again, or with no <see cref="FieldFigure.ActorScene"/> a thing to
/// look at. Put scenes/world/ward_person.tscn or ward_thing.tscn anywhere in the map's landmark scene; the field finds it by
/// its group. <see cref="Talks"/> holds the lines. With a <see cref="Path"/> they walk it and wait while the party stands in
/// their way. The party can walk through them, so they never shut a lane.
/// </summary>
public partial class WardPerson : FieldFigure
{
    public static readonly StringName Group = "ward_people";

    /// <summary>The name stage cues and <see cref="PoseMark"/>s call them by.</summary>
    [Export] public StringName PersonId { get; set; } = "";

    /// <summary>Draw this hero as in the party, in place of <see cref="FieldFigure.Definition"/>. A hero who has joined is not placed.</summary>
    [Export] public StringName HeroId { get; set; } = "";

    /// <summary>The looping clip they stand with. Empty: the art's own.</summary>
    [Export] public StringName IdleClip { get; set; } = "";

    /// <summary>The picture of <see cref="IdleClip"/> they start on, so that people with the same work do not move as one.</summary>
    [Export] public int StartFrame { get; set; }

    /// <summary>The clip they walk with. Empty: the art's own.</summary>
    [Export] public StringName WalkClip { get; set; } = "";

    /// <summary>Points they walk to in turn, from the last back to the first. A <see cref="PoseMark"/> gives the clip and the
    /// facing of the pause there.</summary>
    [Export] public Marker3D[] Path { get; set; } = Array.Empty<Marker3D>();

    /// <summary>They go back the way they came from the last point, in place of round to the first.</summary>
    [Export] public bool ThereAndBack { get; set; }
    [Export] public float WalkSpeed { get; set; } = 0.9f;

    /// <summary>Their speed on the way back of <see cref="ThereAndBack"/>, where they go with the art's own walk and empty
    /// hands. 0: they come back as they went.</summary>
    [Export] public float WalkBackSpeed { get; set; }

    /// <summary>Metres per second at which the feet of <see cref="WalkClip"/> stay in place. 0: <see cref="WalkSpeed"/>. The
    /// art's own walk knows its speed.</summary>
    [Export] public float WalkClipSpeed { get; set; }

    /// <summary>The picture of <see cref="WalkClip"/> they stand on along their path, counted from 0, for one who carries
    /// something. Under 0 they stand with the art's own clip.</summary>
    [Export] public int StillFrame { get; set; } = -1;

    /// <summary>Seconds they stay at each end of the path and at each <see cref="PoseMark"/>, or at every point of a loop without one.</summary>
    [Export] public float PauseSeconds { get; set; } = 2.5f;

    /// <summary>Metres to someone of the party in their way under which they stand still on their path.</summary>
    [Export] public float StopDistance { get; set; } = 1.3f;

    /// <summary>The step at which they leave their place for good, and the points they walk by. They stay at the last one. A map
    /// entered after that step has them there already.</summary>
    [Export] public string MovesAfter { get; set; } = "";
    [Export] public Marker3D[] MovesAlong { get; set; } = Array.Empty<Marker3D>();
    [Export] public Vector2 MovedFacing { get; set; } = Vector2.Down;
    [Export] public float MoveSpeed { get; set; } = 1.6f;

    /// <summary>The clip that gets them up from a seated <see cref="IdleClip"/>, before they go along <see cref="MovesAlong"/>.
    /// Until then nobody turns them. Empty: they stand.</summary>
    [Export] public StringName RiseClip { get; set; } = "";

    [Export] public TalkEntry[] Talks { get; set; } = Array.Empty<TalkEntry>();

    /// <summary>They stop their work and turn to whoever talks to them.</summary>
    [Export] public bool TurnsToTalk { get; set; } = true;

    /// <summary>They are on the map from one step to another. Read as the party comes in, so nobody appears or goes in sight.</summary>
    [Export] public string HereAfter { get; set; } = "";
    [Export] public string GoneAfter { get; set; } = "";

    /// <summary>Metres of the box round this node in which the interact key works.</summary>
    [Export] public Vector3 ReachSize { get; set; } = new(2f, 1f, 2f);

    /// <summary>Metres above the floor the key cue floats, or 0 for the field's own height.</summary>
    [Export] public float CueHeight { get; set; }

    /// <summary>Metres they are above the floor, for one who lies on a bench.</summary>
    [Export] public float Lift { get; set; }

    private readonly record struct Stop(Vector3 At, Vector2 Facing, StringName Clip);

    /// <summary>Metres to someone of the party on any side under which they stand still.</summary>
    private const float TouchDistance = 0.6f;

    /// <summary>Metres farther off the party must be before they go on, so they do not start and stop by turns.</summary>
    private const float ClearDistance = 0.3f;

    /// <summary>The cosine of the widest angle off their way at which the party is still in it.</summary>
    private const float InWayCosine = 0.5f;

    private Func<IEnumerable<Vector3>>? _party;
    private Func<bool>? _allStill;
    private Stop[] _path = Array.Empty<Stop>();
    private bool[] _stays = Array.Empty<bool>();
    private Vector3[] _move = Array.Empty<Vector3>();
    private uint _solid;
    private Stop _home;
    private Stop? _pose;
    private int _next, _step = 1, _leg = -1;
    private float _pause;
    private bool _talking, _walking, _waiting, _moved, _settled = true;

    public StorySpot Reach => GetNode<StorySpot>("%Reach");

    private bool GoesBackEmpty => _step < 0 && WalkBackSpeed > 0f && _pose == null && _leg < 0;

    /// <summary>Metres per second on the way they go now.</summary>
    public float Pace => GoesBackEmpty ? WalkBackSpeed : WalkSpeed;

    /// <summary>True while a <see cref="WardMoment"/> has them. They do not answer then.</summary>
    public bool Posed => _pose != null;

    /// <summary>True while they sit, until <see cref="RiseClip"/> has them up.</summary>
    public bool Seated => !RiseClip.IsEmpty && !_moved;

    /// <summary>True while they do the work of <see cref="IdleClip"/>, seated or not.</summary>
    public bool AtWork => !IdleClip.IsEmpty && Actor?.Sprite.HeldPose == IdleClip;

    /// <summary>True while they walk along <see cref="MovesAlong"/>.</summary>
    public bool Leaving => _moved && !_settled && _pose == null;

    public override void _Ready()
    {
        ActorId = PersonId;
        Waits = true;
        if (!HeroId.IsEmpty) Definition = EnemySpriteMap.Definition(HeroSpriteMap.FolderFor(HeroId));
        base._Ready();
        AddToGroup(Group);
        GetNode<CollisionShape3D>("%ReachShape").Shape = new BoxShape3D { Size = ReachSize };
        Reach.CueHeight = CueHeight;
        Rest(IdleClip);
        if (StartFrame > 0 && Actor?.Sprite is { } sprite && sprite.PicturesIn(IdleClip) is > 0 and var count)
            sprite.HoldPose(IdleClip, stays: false, StartFrame % count);
        SetPhysicsProcess(false);
    }

    public bool IsHere(WorldState state) => state.StepDone(HereAfter) && (GoneAfter.Length == 0 || !state.StepDone(GoneAfter));

    /// <summary>Stand on the built floor and start. The points of the path stay where they are placed now, also under this node.</summary>
    /// <param name="party">Where each of the party stands.</param>
    /// <param name="allStill">True while nobody walks their path: in a talk, a scene or a <see cref="WardMoment"/>.</param>
    public void Settle(Func<Vector3, float> heightAt, Func<IEnumerable<Vector3>> party, Func<bool> allStill)
    {
        HeightAt = heightAt;
        (_party, _allStill) = (party, allStill);
        _path = Path.Select(point => point is PoseMark mark ? new Stop(mark.GlobalPosition, mark.Facing, mark.Clip) : new Stop(point.GlobalPosition, Vector2.Zero, "")).ToArray();
        bool everyPoint = !ThereAndBack && !Path.Any(point => point is PoseMark);
        _stays = Path.Select((point, i) => everyPoint || point is PoseMark || ThereAndBack && (i == 0 || i == Path.Length - 1)).ToArray();
        if (_path.Length > 0) SetSolid(false);
        _move = MovesAlong.Select(point => point.GlobalPosition).ToArray();
        GlobalPosition = OnGround(GlobalPosition);
        _home = new Stop(GlobalPosition, Facing, IdleClip);
        _settled = _path.Length == 0;
        SetPhysicsProcess(Actor != null);
    }

    /// <summary>Leave for the last of <see cref="MovesAlong"/> once <see cref="MovesAfter"/> is done.</summary>
    public void MoveOn(WorldState state, bool atOnce)
    {
        if (_moved || _move.Length == 0 || !state.StepDone(MovesAfter)) return;
        _moved = true;
        if (!RiseClip.IsEmpty)
        {
            IdleClip = "";
            if (atOnce) Rest("");
            else if (Actor is { } actor)
            {
                actor.Sprite.HoldPose(RiseClip, stays: true);
                _pause = actor.Sprite.ClipSeconds(RiseClip);
            }
        }
        if (_path.Length > 0) SetSolid(true);
        _path = Array.Empty<Stop>();
        _home = new Stop(OnGround(_move[^1]), MovedFacing, IdleClip);
        _settled = false;
        if (!atOnce)
        {
            _leg = 0;
            return;
        }
        GlobalPosition = _home.At;
        Arrive(_home);
    }

    public void TalkTo(Vector3 from)
    {
        _talking = true;
        if (Actor is not { } actor) return;
        Halt();
        if (!TurnsToTalk || Seated) return;
        LeaveWork();
        actor.Face(Plane(from) - Plane(GlobalPosition));
    }

    public void TalkOver()
    {
        if (!_talking) return;
        _talking = false;
        if (GoHome()) return;
        if (Actor == null || !TurnsToTalk || Seated || _walking) return;
        if (_path.Length == 0 && _leg < 0) Face(_home.Facing);
        if (_pose == null && _path.Length > 0) StandOnPath(_pause > 0f ? _path[Before(_next)].Clip : "");
        else TakeUp(IdleClip);
    }

    public override void Face(Vector2 facing)
    {
        if (!Seated) base.Face(facing);
    }

    /// <summary>Go to <paramref name="at"/> and hold <paramref name="clip"/> there, until <see cref="Unpose"/>.</summary>
    public void Pose(Vector3 at, Vector2 facing, StringName clip, bool atOnce)
    {
        _pose = new Stop(OnGround(at), facing, clip);
        _pause = 0f;
        _settled = false;
        if (!atOnce) return;
        GlobalPosition = _pose.Value.At;
        Arrive(_pose.Value);
    }

    /// <summary>Go back to their own place or path.</summary>
    public void Unpose()
    {
        if (_pose == null) return;
        _pose = null;
        _settled = false;
    }

    public override void _PhysicsProcess(double delta)
    {
        if (_way is { } way)
        {
            if (StepToward(way.At, WalkSpeed, (float)delta)) FinishWay();
            return;
        }
        if (_talking || _settled) return;
        bool onPath = _pose == null && _path.Length > 0;
        if (onPath && (_allStill?.Invoke() == true || PartyInWay()))
        {
            Halt();
            return;
        }
        if (_pause > 0f)
        {
            _pause -= (float)delta;
            return;
        }
        if (_leg >= 0 && _pose == null)
        {
            if (StepToward(_move[_leg], MoveSpeed, (float)delta) && ++_leg == _move.Length) _leg = -1;
            return;
        }
        var stop = _pose ?? (onPath ? _path[_next] : _home);
        if (!StepToward(stop.At, Pace, (float)delta)) return;
        if (!onPath)
        {
            Arrive(stop);
            return;
        }
        if (_stays[_next])
        {
            Arrive(stop);
            _settled = false;
            _pause = PauseSeconds;
        }
        Advance();
    }

    private void Advance()
    {
        if (_path.Length < 2) return;
        if (ThereAndBack && (_next + _step < 0 || _next + _step >= _path.Length)) _step = -_step;
        _next = (_next + _step + _path.Length) % _path.Length;
    }

    /// <summary>The point they came from on the way to <paramref name="point"/>.</summary>
    private int Before(int point) => (point - _step + _path.Length) % _path.Length;

    /// <summary>True while someone of the party stands close ahead, or touches them. While they pause nobody is in their way.</summary>
    private bool PartyInWay()
    {
        if (_pause > 0f || _party == null) return _waiting = false;
        var here = Plane(GlobalPosition);
        var way = (Plane(_path[_next].At) - here).Normalized();
        float more = _waiting ? ClearDistance : 0f;
        return _waiting = _party().Any(member =>
        {
            var to = Plane(member) - here;
            float far = to.Length();
            return far < TouchDistance + more || far < StopDistance + more && to.Dot(way) > far * InWayCosine;
        });
    }

    private void SetSolid(bool solid)
    {
        if (GetNodeOrNull<CollisionObject3D>("Body") is not { } body) return;
        if (!solid) _solid = body.CollisionLayer;
        body.CollisionLayer = solid ? _solid : 0;
    }

    /// <summary>One step of the walk. True once they are there.</summary>
    private bool StepToward(Vector3 goal, float speed, float delta)
    {
        var way = Plane(goal) - Plane(GlobalPosition);
        float step = speed * delta;
        if (way.Length() <= step)
        {
            GlobalPosition = OnGround(goal);
            return true;
        }
        way = way.Normalized();
        GlobalPosition = OnGround(GlobalPosition + new Vector3(way.X, 0f, way.Y) * step);
        float own = OnWay ? _wayClipSpeed : WalkClipSpeed;
        Actor!.Sprite.WalkClip = OnWay ? _wayClip : GoesBackEmpty ? "" : WalkClip;
        Actor.Face(way);
        Actor.Sprite.SetPace(true, speed, own > 0f ? own : speed);
        _walking = true;
        return false;
    }

    private void Arrive(Stop stop)
    {
        bool walked = _walking;
        _settled = true;
        Halt();
        Face(stop.Facing);
        if (_pose == null && _path.Length > 0) StandOnPath(stop.Clip);
        else if (walked) TakeUp(stop.Clip);
        else Rest(stop.Clip);
    }

    private void Halt()
    {
        if (!_walking || Actor is not { } actor) return;
        _walking = false;
        actor.Sprite.SetPace(false, 0f, 0f);
        actor.Sprite.WalkClip = "";
        if (_pose == null && _path.Length > 0) StandOnPath("");
        else Rest(IdleClip);
    }

    /// <summary>Stand on the path with <paramref name="clip"/>, or with what they carry still in their hands.</summary>
    private void StandOnPath(StringName clip)
    {
        if (clip.IsEmpty && StillFrame >= 0 && !GoesBackEmpty) Actor?.Sprite.HoldPose(WalkClip, stays: true, StillFrame, still: true);
        else Rest(clip);
    }

    private void Rest(StringName clip)
    {
        if (Actor is { } actor) actor.Sprite.HeldPose = clip;
    }

    private Vector3 OnGround(Vector3 at) => HeightAt == null ? at : at with { Y = HeightAt(at) + Lift };

    private static Vector2 Plane(Vector3 world) => new(world.X, world.Z);
}
