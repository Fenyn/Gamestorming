using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>One hero on the map the party is on: walks them along the way of the stretch of the day they are in, and has them work at its end.</summary>
public sealed class HeroRound(WardPerson person, HeroSchedules schedules, RoundsGround ground, Vector3 origin, int salt)
{
    /// <summary>Metres within which they set out from where they stand and not from the spot itself, which someone else may have had.</summary>
    private const float Near = 8f;

    private HeroStretch? _stretch;
    private List<Vector3> _way = [];
    private float _length;
    private double _from;
    private Vector3 _at;
    private Vector3? _goal;
    private ScheduleSpot? _goalOf;
    private int _clip;
    private double _rest;

    public WardPerson Person { get; } = person;

    /// <summary>The ground has changed under the way.</summary>
    public bool Outdated { get; set; }

    /// <summary>The square they stand on or walk to.</summary>
    public Vector2I Square { get; private set; }

    /// <param name="runs">The clock is not stopped.</param>
    /// <param name="taken">The squares of the others.</param>
    public void Show(HeroStretch stretch, double now, bool runs, double delta, Func<HashSet<Vector2I>> taken)
    {
        if (stretch != _stretch || Outdated) SetOut(stretch, now, taken());
        if (stretch.Spot is { } spot)
        {
            Person.LeadStand(_at, WayToLook(spot, now));
            Work(stretch.Does, runs, delta);
        }
        else if (!runs) Person.LeadHalt();
        else
        {
            double share = stretch.Until <= _from ? 1 : Math.Clamp((now - _from) / (stretch.Until - _from), 0, 1);
            var (at, way) = Along((float)share * _length);
            float seconds = (float)delta;
            float speed = seconds > 0f ? Flat(at - _at).Length() / seconds : 0f;
            _at = at;
            if (speed > 0f) Person.LeadOn(at, way, speed);
        }
    }

    private void SetOut(HeroStretch stretch, double now, HashSet<Vector2I> taken)
    {
        bool known = _stretch != null, again = stretch == _stretch;
        (_stretch, Outdated) = (stretch, false);
        if (!again)
        {
            (_clip, _rest) = (0, 0);
            if (Person.Actor is { } actor) actor.Sprite.HeldPose = "";
        }
        if (stretch.Spot != null)
        {
            // The place their walk was to, unless it has gone.
            _at = _goal is { } goal && _goalOf == stretch.Spot && !taken.Contains(RoundsGround.SquareOf(goal)) && ground.HasRoom(goal) ? goal : ground.FreeBeside(World(stretch.Start), taken);
            (_goal, _goalOf) = (_at, stretch.Spot);
            Square = RoundsGround.SquareOf(_at);
            return;
        }
        var start = World(stretch.Start);
        bool fromHere = known && (again || Flat(_at - start).Length() <= Near);
        var end = stretch.Goal != null ? ground.FreeBeside(World(stretch.End), taken) : World(stretch.End);
        (_goal, _goalOf) = (end, stretch.Goal);
        Square = RoundsGround.SquareOf(end);
        _way = ground.Way(fromHere ? _at : start, end);
        _length = _way.Zip(_way.Skip(1), (one, next) => Flat(next - one).Length()).Sum();
        // On a way found anew halfway, only the rest of the time is left for the rest of the way.
        _from = again ? now : stretch.From;
        if (!fromHere) _at = Along((float)stretch.ShareAt(now) * _length).At;
    }

    private Vector2 WayToLook(ScheduleSpot spot, double now)
    {
        string[] ways = spot.Face.Split(' ');
        string way = ways[(int)((now + salt) / Math.Max(1, schedules.TurnMinutes)) % ways.Length];
        return new Vector2(way.Count(letter => letter == 'e') - way.Count(letter => letter == 'w'), way.Count(letter => letter == 's') - way.Count(letter => letter == 'n'));
    }

    /// <summary>Play the clips of the work one after another, stand for a moment, and begin again.</summary>
    private void Work(string? does, bool runs, double delta)
    {
        if (does == null || !runs || Person.Actor?.Sprite is not { } sprite) return;
        if (!sprite.HeldPose.IsEmpty)
        {
            if (!sprite.ClipOver) return;
            sprite.HeldPose = "";
        }
        var work = schedules.Works[does];
        if (work.Clips.Any(clip => sprite.PicturesIn(clip) == 0 && sprite.PicturesIn(clip + sprite.DrawnView) == 0) || (_rest -= delta) > 0) return;
        sprite.HoldPose(work.Clips[_clip], stays: false);
        _clip = (_clip + 1) % work.Clips.Length;
        _rest = _clip == 0 ? work.Rest : 0;
    }

    private (Vector3 At, Vector2 Way) Along(float metres)
    {
        for (int i = 1; i < _way.Count; i++)
        {
            var step = Flat(_way[i] - _way[i - 1]);
            float length = step.Length();
            if (metres > length && i < _way.Count - 1)
            {
                metres -= length;
                continue;
            }
            return (length < 0.001f ? _way[i] : _way[i - 1].Lerp(_way[i], Mathf.Min(1f, metres / length)), step.Normalized());
        }
        return (_way[^1], Vector2.Zero);
    }

    private Vector3 World(SchedulePoint point) => origin + new Vector3((float)point.X, 0f, (float)point.Y);

    private static Vector2 Flat(Vector3 way) => new(way.X, way.Z);
}
