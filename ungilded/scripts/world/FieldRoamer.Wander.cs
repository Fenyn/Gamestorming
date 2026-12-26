using Godot;
using Ungilded.Content;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// The roamer's moves. Rest: count down, then pick a tile within range of home that a straight line
/// of open floor reaches, and walk to it. Walk: move to the picked point at <see cref="WanderSpeed"/>.
/// Alert: the leader came in sight; stand still facing it for <see cref="AlertSeconds"/> under the
/// emote, then chase. Chase: run at the leader at <see cref="ChaseSpeed"/> while it stays in reach and
/// the line to it is open floor, else rest. Every step is refused when the tile it lands on is not
/// open, so it never leaves its floor or its screen. It touches the leader by overlap, so a leader
/// that walks into a resting or alerted roamer counts too.
/// </summary>
public partial class FieldRoamer
{
    private enum State { Rest, Walk, Alert, Chase, Watch, Sleep, Wake, Settle }

    private State _state = State.Rest;
    private float _rest;
    private float _alert;
    private Vector3 _target;

    /// <summary>Metres per second it moved last frame.</summary>
    public float Speed { get; private set; }

    public override void _PhysicsProcess(double delta)
    {
        if (Frozen || _actor == null) return;
        float dt = (float)delta;
        if (_startle > 0f) _startle -= dt;

        if (_startle <= 0f && !_touched && Leader != null && OverlapsBody(Leader))
        {
            _touched = true;
            SetMoving(false);
            Touched?.Invoke(this);
            return;
        }

        if (_startle <= 0f) Notice();

        switch (_state)
        {
            case State.Rest:
                Speed = 0f;
                _rest -= dt;
                if (Sleeps && _rest <= 0f)
                {
                    GoToSleep();
                    break;
                }
                if (_rest <= 0f && PickWander(out _target)) _state = State.Walk;
                else if (_rest <= 0f) _rest = RestSeconds * 0.5f;
                break;
            case State.Walk:
                if (!StepToward(_target, WanderSpeed, dt)) BeginRest();
                break;
            case State.Alert:
                _alert -= dt;
                if (_alert <= 0f) _state = State.Chase;
                break;
            case State.Chase:
                if (Leader == null || !LeaderInSight(LoseMetres))
                {
                    if (Temper.Nature != RoamerNature.Hunts && LeaderNear(WarnMetres + CalmMetres)) BeginWatch();
                    else BeginRest();
                    break;
                }
                StepToward(Leader.GlobalPosition, ChaseSpeed, dt);
                break;
            case State.Watch:
                Watch(dt);
                break;
        }
        SetMoving(_state is State.Walk or State.Chase);
    }

    /// <summary>Stop where it stands, turn to the leader and show the alert emote.</summary>
    private void BeginAlert()
    {
        bool hangs = Asleep && Perch != null;
        _state = State.Alert;
        if (hangs) LetGo();
        else Pose("");
        _alert = AlertSeconds;
        Speed = 0f;
        SetMoving(false);
        if (Leader != null && !hangs) Face(Leader.GlobalPosition - GlobalPosition);
        _actor?.ShowEmote(AlertEmote, AlertEmoteHold);
        Alerts++;
        Alerted?.Invoke(this);
    }

    private void BeginRest()
    {
        _state = State.Rest;
        Speed = 0f;
        _rest = RestSeconds * (0.5f + (float)_rng.NextDouble());
    }

    /// <summary>Move toward <paramref name="to"/> on the ground plane. False once there, or when the
    /// next step would leave open floor.</summary>
    private bool StepToward(Vector3 to, float speed, float dt)
    {
        var here = GlobalPosition;
        var offset = new Vector3(to.X - here.X, 0f, to.Z - here.Z);
        float distance = offset.Length();
        float step = speed * dt;
        if (distance <= step)
        {
            if (distance > 0f && IsOpenAt(to)) Move(new Vector3(to.X, here.Y, to.Z), offset);
            Speed = 0f;
            return false;
        }
        var next = here + offset / distance * step;
        if (!IsOpenAt(next))
        {
            Speed = 0f;
            return false;
        }
        Move(next, offset);
        Speed = speed;
        return true;
    }

    private void Move(Vector3 next, Vector3 heading)
    {
        if (Ground != null) next.Y = Ground.HeightAt(next);
        GlobalPosition = next;
        Face(heading);
    }

    /// <summary>A random open tile within <see cref="Range"/> of home that a straight line of open
    /// floor from here reaches, as a world point; false after a few misses.</summary>
    private bool PickWander(out Vector3 target)
    {
        var here = GlobalPosition;
        for (int tries = 0; tries < 8; tries++)
        {
            var tile = new PF2eVec(Home.x + _rng.Next(-Range, Range + 1), Home.y + _rng.Next(-Range, Range + 1));
            if (!(IsOpen?.Invoke(tile) ?? false) || tile == GridSpace.WorldToGrid(here)) continue;
            var point = new Vector3(tile.x + 0.5f, here.Y, tile.y + 0.5f);
            if (!LineOpen(here, point)) continue;
            target = point;
            return true;
        }
        target = default;
        return false;
    }

    private bool LeaderInSight(float within)
    {
        return LeaderNear(within) && LineOpen(GlobalPosition, Leader!.GlobalPosition);
    }

    private bool LeaderNear(float within)
    {
        if (Leader == null) return false;
        var offset = Leader.GlobalPosition - GlobalPosition;
        return new Vector2(offset.X, offset.Z).Length() <= within;
    }

    /// <summary>True when every <see cref="LineStep"/> sample from <paramref name="a"/> to
    /// <paramref name="b"/> stands on an open tile.</summary>
    private bool LineOpen(Vector3 a, Vector3 b)
    {
        var offset = new Vector3(b.X - a.X, 0f, b.Z - a.Z);
        float length = offset.Length();
        int samples = Mathf.CeilToInt(length / Mathf.Max(LineStep, 0.05f));
        for (int i = 1; i <= samples; i++)
            if (!IsOpenAt(a + offset * (i / (float)samples))) return false;
        return true;
    }

    private bool IsOpenAt(Vector3 world) => IsOpen?.Invoke(GridSpace.WorldToGrid(world)) ?? false;
}
