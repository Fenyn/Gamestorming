using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using static Ungilded.World.FloorPlane;

namespace Ungilded.World;

/// <summary>The talk of a <see cref="FieldSegment"/> under way: who it is with, how the two come together, and how it ends.
/// Its start raises <see cref="FieldSegment.SpotTriggered"/> with <see cref="TalkTrigger"/>; the host then plays the entry
/// <see cref="BeginTalk"/> returns and ends with <see cref="EndTalk"/>.</summary>
public partial class FieldTalk : Node
{
    private PartyHold _hold = null!;
    private BuiltFloor _floor = null!;
    private FieldParty _party = null!;
    private FieldPeople _people = null!;
    private FieldActors _actors = null!;
    private FieldScenes _scenes = null!;
    private FieldFraming _framing = null!;

    internal void Wire(PartyHold hold, BuiltFloor floor, FieldParty party, FieldPeople people, FieldActors actors, FieldScenes scenes, FieldFraming framing)
    {
        _hold = hold;
        _floor = floor;
        _party = party;
        _people = people;
        _actors = actors;
        _scenes = scenes;
        _framing = framing;
    }

    /// <summary>A talk starts: the screen, and the id of the one it is with or "".</summary>
    internal event Action<string, string>? Started;

    /// <summary>The leader's walk to the one they are about to talk to (<see cref="TalkEntry.MeetAt"/>), before the text box opens.</summary>
    private async Task MeetAsync()
    {
        if (_talk is not { Person: { } person } talk || talk.Entry.MeetAt.IsEmpty || _party.Walker is not { } leader) return;
        if (Flat(person.GlobalPosition - leader.GlobalPosition).Length() <= talk.Entry.MeetWithin) return;
        bool there = false;
        _framing.FrameMeeting(talk.Entry.FramesClose);
        if (!_actors.WalkToMark(leader.HeroId, talk.Entry.MeetAt, () => there = true)) return;
        while (!there && _actors.Walks(leader))
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            if (!IsInstanceValid(this) || !IsInsideTree()) return;
        }
    }

    /// <summary>The beat id of every talk. The host asks for the lines.</summary>
    public const string TalkTrigger = "talk";

    private CurrentTalk? _talk;

    /// <summary>The camera and the actors follow the talk too, so all three change together.</summary>
    private void SetTalk(CurrentTalk? talk) => _talk = _actors.Talk = _framing.Talk = talk;

    /// <summary>The floor goes, and with it whoever the talk was with.</summary>
    internal void Forget() => SetTalk(null);

    /// <summary>A talk with a person of the field is under way.</summary>
    public bool Talking => _talk != null;

    /// <summary>Longest wait for someone on their way to a talk.</summary>
    [Export] public float GatherSeconds { get; set; } = 5f;

    internal void TalkTo(StorySpot spot)
    {
        var person = _people.ByReach[spot];
        if (_people.TalkOf(person) is { } entry) StartTalk(spot.ScreenId, entry, person);
    }

    /// <summary>Start the talk of the box the leader stands in that needs no key (<see cref="TalkEntry.StartsByItself"/>).</summary>
    internal void StartStanding()
    {
        if (_hold.Blocked || _talk != null) return;
        foreach (var (reach, person) in _people.ByReach)
        {
            if (!reach.LeaderInside || _people.TalkOf(person) is not { StartsByItself: true } entry) continue;
            StartTalk(reach.ScreenId, entry, person);
            return;
        }
    }

    /// <summary>Hold the talk under way until the one it is with has come, and until nobody of the party hides the other.</summary>
    public async Task GatherAsync(string trigger)
    {
        if (trigger != TalkTrigger) return;
        await WaitForSpeaker();
        if (!IsInstanceValid(this) || !IsInsideTree()) return;
        await MeetAsync();
        if (!IsInstanceValid(this) || !IsInsideTree()) return;
        if (_talk?.Person is TurnBack back) _framing.OpenView(back);
        await StandBesideAsync();
    }

    private async Task WaitForSpeaker()
    {
        if (_talk?.Person is not { Leaving: true } person) return;
        for (double waited = 0; waited < GatherSeconds && IsInstanceValid(person) && person.Leaving; waited += GetPhysicsProcessDeltaTime())
        {
            await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
            if (!IsInstanceValid(this) || !IsInsideTree()) return;
        }
    }

    internal void StartTalk(string screen, TalkEntry entry, WardPerson? person)
    {
        if (!entry.With.IsEmpty) person = _people.ByReach.Values.FirstOrDefault(p => p.PersonId == entry.With) ?? person;
        SetTalk(new CurrentTalk(entry, person));
        Started?.Invoke(screen, person?.PersonId ?? "");
    }

    /// <summary>Turn the two to each other. Returns what to play, or null when <paramref name="trigger"/> is no talk.</summary>
    public TalkEntry? BeginTalk(string trigger)
    {
        if (trigger != TalkTrigger || _talk is not { } talk) return null;
        if (talk.Person is { } person && _party.Walker != null && (person.Actor != null || !talk.Entry.StartsByItself))
        {
            if (!talk.Entry.Overheard) person.TalkTo(_party.Walker.GlobalPosition);
            _party.Walker.Face(new Vector2(person.GlobalPosition.X - _party.Walker.GlobalPosition.X, person.GlobalPosition.Z - _party.Walker.GlobalPosition.Z));
        }
        return talk.Entry;
    }

    public void EndTalk()
    {
        _framing.CloseView();
        _actors.EndActs();
        foreach (var person in _people.ByReach.Values.Where(IsInstanceValid)) person.TalkOver();
        SetTalk(null);
        // Before anyone sets out for home from the place where the moment wants them.
        _people.StartDueMoment();
    }

    /// <summary>End the talk of a <see cref="TurnBack"/>: the camera comes back while the party walks. Nothing for any other talk.</summary>
    public async Task TurnBackAsync()
    {
        if (_talk?.Person is not TurnBack back || _party.Walker == null) return;
        WalkBack(back);
        double seconds = _framing.HasView ? back.ViewSeconds : 0d;
        if (_framing.HasView) _framing.MoveView(back, 0f);
        for (double waited = 0; waited < seconds || _actors.AnyWalks; waited += GetProcessDeltaTime())
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            if (!IsInstanceValid(this) || !IsInsideTree()) return;
        }
        _framing.CloseView();
    }

    private void WalkBack(TurnBack back)
    {
        var leader = _party.Walker!;
        var way = back.BackWay == Vector2.Zero ? -leader.Facing : back.BackWay.Normalized();
        float metres = back.MetresBack(leader.GlobalPosition, way);
        var step = new Vector3(way.X, 0f, way.Y) * metres;
        if (!_actors.WalkTo(leader, leader.GlobalPosition + step, way))
        {
            GD.PushWarning($"[FieldSegment] {back.Name}: no floor {metres:0.0} m back along {way}.");
            return;
        }
        if (_party.Companion is { Posted: false } friend) _actors.WalkTo(friend, friend.GlobalPosition + step, way);
    }
}
