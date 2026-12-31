using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Story;
using Ungilded.Terrain;

namespace Ungilded.World;

/// <summary>The people and things of a <see cref="FieldSegment"/> the player talks to (<see cref="WardPerson"/>), with what each has to
/// say now. <see cref="FieldTalk"/> runs the talk.</summary>
public partial class FieldPeople : Node3D
{
    private FieldInputs _inputs = null!;
    private PartyHold _hold = null!;
    private BuiltFloor _floor = null!;
    private FieldParty _party = null!;

    internal void Wire(FieldInputs inputs, PartyHold hold, BuiltFloor floor, FieldParty party)
    {
        _inputs = inputs;
        _hold = hold;
        _floor = floor;
        _party = party;
    }

    private TerrainStage Stage => _inputs.Stage;
    private WorldState State => _inputs.State;

    private readonly Dictionary<StorySpot, WardPerson> _people = new();

    internal IReadOnlyDictionary<StorySpot, WardPerson> ByReach => _people;
    private readonly List<StepSwap> _swaps = new();

    /// <summary>The folder with the lines of those whose scene gives them no <see cref="WardPerson.Talks"/>: the
    /// <see cref="DialogueSequence"/> "name_1.tres", by the name of their node in small letters. Without that file they are silent.</summary>
    [Export(PropertyHint.Dir)] public string WordsFolder { get; set; } = "";

    /// <summary>The folder with the <see cref="WardTalks"/> of those whose lines change with the story: "name.tres", by the name of
    /// their node in small letters. They come before a file in <see cref="WordsFolder"/>.</summary>
    [Export(PropertyHint.Dir)] public string StepsFolder { get; set; } = "";

    /// <summary>Someone who can be talked to stands on the map. The area is their reach.</summary>
    internal event Action<StorySpot>? PersonAdded;

    /// <summary>Someone is about to go from the map.</summary>
    internal event Action<StorySpot>? PersonRemoving;

    internal void WirePeople()
    {
        foreach (var (screen, person) in _floor.OnMaps<WardPerson>(WardPerson.Group).ToList()) WirePerson(screen, person);
        _hours.AddRange(_floor.OnMaps<DoorHours>(DoorHours.Group));
        _moments.AddRange(_floor.OnMaps<WardMoment>(WardMoment.Group).Select(found => found.Node));
        _swaps.AddRange(_floor.OnMaps<StepSwap>(StepSwap.Group).Select(found => found.Node));
    }

    private void WirePerson(string screen, WardPerson person)
    {
        if (!person.IsHere(State) || HasJoined(person.HeroId))
        {
            person.QueueFree();
            return;
        }
        if (person.Talks.Length == 0) person.Talks = TalksOf(person.Name);
        person.Settle(at => _floor.Ground.HeightAt(at), _party.Figures, HasRoom, () => _hold.Blocked || _moment != null);
        person.MoveOn(State, atOnce: true);
        if (person.Actor is { } actor)
        {
            actor.Lantern.Carried = _party.LanternGiven;
            actor.Lantern.Lit = _party.LanternLit;
            if (!_figures.Contains(person)) _figures.Add(person);
        }
        var reach = person.Reach;
        reach.ScreenId = screen;
        reach.CollisionMask = _party.PartyLayers;
        _people[reach] = person;
        PersonAdded?.Invoke(reach);
    }

    /// <summary>Chest height, over kerbs and under signs.</summary>
    private const float RoomRayHeight = 0.9f;

    /// <summary>True when the floor from one place to the other is whole and nothing solid stands on it.</summary>
    private bool HasRoom(Vector3 from, Vector3 to)
    {
        if (_party.Walker == null || !_party.ClearFloor(from, to)) return false;
        var up = Vector3.Up * RoomRayHeight;
        return GetWorld3D().DirectSpaceState.IntersectRay(PhysicsRayQueryParameters3D.Create(from + up, to + up, _party.Walker.CollisionMask)).Count == 0;
    }

    internal TalkEntry[] TalksOf(string name)
    {
        string file = StepsFolder.PathJoin($"{name.ToLowerInvariant()}.tres");
        return StepsFolder.Length > 0 && ResourceLoader.Exists(file) && ResourceLoader.Load(file) is WardTalks talks ? talks.Entries.ToArray() : WordsOf(name);
    }

    private TalkEntry[] WordsOf(string name)
    {
        string file = WordsFolder.PathJoin($"{name.ToLowerInvariant()}_1.tres");
        if (WordsFolder.Length == 0 || !ResourceLoader.Exists(file)) return System.Array.Empty<TalkEntry>();
        if (ResourceLoader.Load(file) is DialogueSequence lines) return new[] { new TalkEntry { Sequence = lines } };
        GD.PushWarning($"[FieldSegment] {file} is not a DialogueSequence, so {name} stays silent.");
        return System.Array.Empty<TalkEntry>();
    }

    private void RemovePerson(WardPerson person)
    {
        PersonRemoving?.Invoke(person.Reach);
        _people.Remove(person.Reach);
        _figures.Remove(person);
        person.Visible = false;
        person.QueueFree();
    }

    internal void FreePeople()
    {
        _people.Clear();
        _hours.Clear();
        _moments.Clear();
        _swaps.Clear();
        _moment = null;
        _party.Companion?.LeavePost();
    }

    /// <summary>False for someone who has nothing to say now. True for every other kind of spot.</summary>
    internal bool Answers(StorySpot spot) =>
        spot.Kind != StorySpotKind.Talk || _people.TryGetValue(spot, out var person) && !person.Posed && TalkOf(person) is { StartsByItself: false };

    internal void ShowSwaps()
    {
        foreach (var swap in _swaps) swap.Show(State);
    }

    /// <summary>What <paramref name="person"/> has to say now, or null.</summary>
    internal TalkEntry? TalkOf(WardPerson person) => person is TurnBack back ? _moment == null ? back.Entry(_party.Companion != null) : null : TalkEntry.Now(person.Talks, State);
}
