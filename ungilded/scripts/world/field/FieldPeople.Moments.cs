using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>The <see cref="WardMoment"/> that runs on the built floor of a <see cref="FieldSegment"/>, if any.</summary>
public partial class FieldPeople
{
    private readonly List<WardMoment> _moments = new();
    private WardMoment? _moment;

    /// <summary>True while a moment runs in which the run cannot be saved.</summary>
    public bool SavesBlocked => _moment is { BlocksSaves: true };

    /// <summary>Start or end a moment as the steps say. With <paramref name="atOnce"/> everyone is in place already, as when a
    /// save made in it is loaded.</summary>
    internal void RunMoment(bool atOnce)
    {
        var now = _moments.FirstOrDefault(moment => moment.IsOn(State));
        if (now == _moment)
        {
            // Lines over the field put away what the follower holds.
            _party.Companion?.KeepPost();
            return;
        }
        _moment = now;
        foreach (var person in _people.Values) person.Unpose();
        if (_party.Companion is { Posted: true } back)
        {
            back.LeavePost();
            back.CatchUp();
        }
        if (now == null) return;
        foreach (var mark in now.Poses)
            foreach (var person in _people.Values.Where(p => p.PersonId == mark.PersonId))
                person.Pose(mark.GlobalPosition, mark.Facing, mark.Clip, atOnce);
        PoseCompanion(atOnce);
    }

    /// <summary>Start the moment the steps ask for, when it is not the one that runs.</summary>
    internal void StartDueMoment()
    {
        if (_moments.FirstOrDefault(moment => moment.IsOn(State)) is { } next && next != _moment) RunMoment(atOnce: false);
    }

    /// <summary>True for the clip a moment of this floor gives the follower. A talk that leads into it leaves the clip running.</summary>
    internal bool HeldInMoment(StringName clip) =>
        !clip.IsEmpty && _moments.Any(moment => moment.Poses.Any(mark => mark.PersonId == _party.Companion?.HeroId && mark.Clip == clip));

    internal void PoseCompanion(bool atOnce)
    {
        if (_party.Companion is { } friend && _moment?.Poses.FirstOrDefault(mark => mark.PersonId == friend.HeroId) is { } mark)
            friend.Post(mark.GlobalPosition, mark.Facing, mark.Clip, atOnce);
    }
}
