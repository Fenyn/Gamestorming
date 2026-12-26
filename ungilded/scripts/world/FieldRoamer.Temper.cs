using Godot;
using Ungilded.Audio;
using Ungilded.Content;
using Ungilded.Terrain;

namespace Ungilded.World;

/// <summary>
/// The roamers that do not hunt (<see cref="Temper"/>). One that warns stops and faces a leader who comes within
/// <see cref="WarnMetres"/>, warns every <see cref="WarnEverySeconds"/>, and charges only within <see cref="ChargeMetres"/>;
/// a leader who goes away is left alone. A sleeper lies at its home until a leader comes within <see cref="WakeMetres"/>,
/// then chases, and goes home to sleep once it has lost the leader.
/// </summary>
public partial class FieldRoamer
{
    private float _warn;

    /// <summary>The folder of its art, which its voice goes by.</summary>
    private string _voice = "";

    /// <summary>True while it sleeps.</summary>
    public bool Asleep => _state == State.Sleep;

    /// <summary>True while it stands and warns the leader off.</summary>
    public bool Warning => _state == State.Watch;

    private bool Sleeps => Temper.Nature == RoamerNature.Sleeps;

    /// <summary>Look for the leader and start what it does about one.</summary>
    private void Notice()
    {
        switch (_state)
        {
            case State.Sleep:
                if (LeaderNear(WakeMetres)) BeginAlert();
                break;
            case State.Watch:
                if (LeaderInSight(ChargeReach)) BeginAlert();
                break;
            case State.Rest or State.Walk:
                if (LeaderInSight(ChargeReach)) BeginAlert();
                else if (Temper.Nature == RoamerNature.Warns && LeaderInSight(WarnMetres)) BeginWatch();
                break;
        }
    }

    private float ChargeReach => Temper.Nature == RoamerNature.Warns ? ChargeMetres : NoticeMetres;

    private void BeginWatch()
    {
        _state = State.Watch;
        _warn = 0f;
        Speed = 0f;
        SetMoving(false);
        _actor?.ShowEmote(WarnEmote, AlertEmoteHold);
        if (Temper.Cries && _voice.Length > 0) SoundBoard.Instance?.PlayVoice("hurt", _voice);
    }

    /// <summary>Stand and face the leader, warning again and again, until the leader is gone.</summary>
    private void Watch(float dt)
    {
        if (Leader == null || !LeaderNear(WarnMetres + CalmMetres))
        {
            Pose("");
            BeginRest();
            return;
        }
        Face(Leader.GlobalPosition - GlobalPosition);
        _warn -= dt;
        if (_warn > 0f || Sleeps) return;
        _warn = WarnEverySeconds;
        Pose(Temper.Pose);
    }

    /// <summary>Walk home and sleep there. With no straight way home it wanders on toward one, and sleeps where it is
    /// when it finds nowhere to go.</summary>
    private void GoToSleep()
    {
        var here = GlobalPosition;
        var home = new Vector3(Home.x + 0.5f, here.Y, Home.y + 0.5f);
        if (GridSpace.WorldToGrid(here) == Home)
        {
            if (Perch != null) TakeHold();
            else FallAsleep();
        }
        else if (LineOpen(here, home))
        {
            _target = home;
            _state = State.Walk;
        }
        else if (PickWander(out _target)) _state = State.Walk;
        else if (Perch != null) BeginRest();
        else FallAsleep();
    }

    private void FallAsleep()
    {
        _state = State.Sleep;
        Speed = 0f;
        if (Perch != null) HangUp();
        else _actor?.Sprite.HoldPose(Temper.Pose, stays: true, still: true);
    }

    private void Pose(string clip) => _actor?.Sprite.HoldPose(clip, stays: false);
}
