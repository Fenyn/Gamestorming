using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Story;

namespace Ungilded.World;

/// <summary>The people and things of a <see cref="FieldSegment"/> the player talks to (<see cref="WardPerson"/>), and the talk under way.
/// The interact key on one raises <see cref="SpotTriggered"/> with <see cref="TalkTrigger"/>; the host then plays the entry
/// <see cref="BeginTalk"/> returns and ends with <see cref="EndTalk"/>.</summary>
public partial class FieldSegment
{
    /// <summary>The beat id of every talk. The host asks for the lines.</summary>
    public const string TalkTrigger = "talk";

    private readonly record struct FieldTalk(TalkEntry Entry, WardPerson? Person);

    private readonly Dictionary<StorySpot, WardPerson> _people = new();
    private readonly List<StepSwap> _swaps = new();
    private FieldTalk? _talk;

    /// <summary>A talk with a person of the field is under way.</summary>
    public bool Talking => _talk != null;

    /// <summary>The folder with the lines of those whose scene gives them no <see cref="WardPerson.Talks"/>: the
    /// <see cref="DialogueSequence"/> "name_1.tres", by the name of their node in small letters. Without that file they are silent.</summary>
    [Export(PropertyHint.Dir)] public string WordsFolder { get; set; } = "";

    /// <summary>The folder with the <see cref="WardTalks"/> of those whose lines change with the story: "name.tres", by the name of
    /// their node in small letters. They come before a file in <see cref="WordsFolder"/>.</summary>
    [Export(PropertyHint.Dir)] public string StepsFolder { get; set; } = "";

    /// <summary>Longest wait for someone on their way to a talk.</summary>
    [Export] public float GatherSeconds { get; set; } = 5f;

    /// <summary>The nodes of a group in the landmark scenes of the built floor, with the map each stands on.</summary>
    private IEnumerable<(string Screen, T Node)> OnMaps<T>(StringName groupName) where T : Node =>
        from node in GetTree().GetNodesInGroup(groupName).OfType<T>()
        from screen in _screens
        where screen.Value.IsAncestorOf(node)
        select (screen.Key, node);

    private void WirePeople()
    {
        foreach (var (screen, person) in OnMaps<WardPerson>(WardPerson.Group).ToList()) WirePerson(screen, person);
        _hours.AddRange(OnMaps<DoorHours>(DoorHours.Group));
        _moments.AddRange(OnMaps<WardMoment>(WardMoment.Group).Select(found => found.Node));
        _swaps.AddRange(OnMaps<StepSwap>(StepSwap.Group).Select(found => found.Node));
        _things.AddRange(OnMaps<StepThing>(StepThing.Group).Select(found => found.Node));
        _marks.AddRange(OnMaps<TalkMark>(TalkMark.Group).Select(found => found.Node));
        WireClipThings();
        ShowSwaps();
        RunMoment(atOnce: true);
    }

    private void WirePerson(string screen, WardPerson person)
    {
        if (!person.IsHere(State) || HasJoined(person.HeroId))
        {
            person.QueueFree();
            return;
        }
        if (person.Talks.Length == 0) person.Talks = TalksOf(person.Name);
        person.Settle(at => Ground.HeightAt(at), Figures, HasRoom, () => Blocked || _moment != null);
        person.MoveOn(State, atOnce: true);
        if (person.Actor is { } actor)
        {
            actor.Lantern.Carried = LanternGiven;
            actor.Lantern.Lit = LanternLit;
            if (!_figures.Contains(person)) _figures.Add(person);
        }
        var reach = person.Reach;
        reach.ScreenId = screen;
        reach.CollisionMask = PartyLayers;
        reach.Entered += (_, _, kind, beat) => OnSpotEntered(reach, kind, beat);
        reach.LeaderStanding += OnStanding;
        _people[reach] = person;
        _spots.Add(reach);
    }

    /// <summary>Chest height, over kerbs and under signs.</summary>
    private const float RoomRayHeight = 0.9f;

    /// <summary>True when the floor from one place to the other is whole and nothing solid stands on it.</summary>
    private bool HasRoom(Vector3 from, Vector3 to)
    {
        if (Walker == null || !ClearFloor(from, to)) return false;
        var up = Vector3.Up * RoomRayHeight;
        return GetWorld3D().DirectSpaceState.IntersectRay(PhysicsRayQueryParameters3D.Create(from + up, to + up, Walker.CollisionMask)).Count == 0;
    }

    private TalkEntry[] TalksOf(string name)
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
        if (_cueOver == person.Reach) ForgetCue();
        _people.Remove(person.Reach);
        _spots.Remove(person.Reach);
        _figures.Remove(person);
        person.Visible = false;
        person.QueueFree();
    }

    private void FreePeople()
    {
        _people.Clear();
        _hours.Clear();
        _moments.Clear();
        _swaps.Clear();
        FreeThings();
        _moment = null;
        _talk = null;
        Companion?.LeavePost();
    }

    /// <summary>False for someone who has nothing to say now. True for every other kind of spot.</summary>
    private bool Answers(StorySpot spot) =>
        spot.Kind != StorySpotKind.Talk || _people.TryGetValue(spot, out var person) && !person.Posed && TalkOf(person) is { StartsByItself: false };

    private void TalkTo(StorySpot spot)
    {
        var person = _people[spot];
        if (TalkOf(person) is { } entry) StartTalk(spot.ScreenId, entry, person);
    }

    /// <summary>Start the talk of the box the leader stands in that needs no key (<see cref="TalkEntry.StartsByItself"/>).</summary>
    private void StartStanding()
    {
        if (Blocked || _talk != null) return;
        foreach (var (reach, person) in _people)
        {
            if (!reach.LeaderInside || TalkOf(person) is not { StartsByItself: true } entry) continue;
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
        if (_talk?.Person is TurnBack back) OpenView(back);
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

    private void StartTalk(string screen, TalkEntry entry, WardPerson? person)
    {
        if (!entry.With.IsEmpty) person = _people.Values.FirstOrDefault(p => p.PersonId == entry.With) ?? person;
        _talk = new FieldTalk(entry, person);
        HideCue();
        SpotTriggered?.Invoke(screen, person?.PersonId ?? "", StorySpotKind.Talk, TalkTrigger);
    }

    /// <summary>Turn the two to each other. Returns what to play, or null when <paramref name="trigger"/> is no talk.</summary>
    public TalkEntry? BeginTalk(string trigger)
    {
        if (trigger != TalkTrigger || _talk is not { } talk) return null;
        if (talk.Person is { } person && Walker != null && (person.Actor != null || !talk.Entry.StartsByItself))
        {
            if (!talk.Entry.Overheard) person.TalkTo(Walker.GlobalPosition);
            Walker.Face(new Vector2(person.GlobalPosition.X - Walker.GlobalPosition.X, person.GlobalPosition.Z - Walker.GlobalPosition.Z));
        }
        return talk.Entry;
    }

    public void EndTalk()
    {
        CloseView();
        _runs.Clear();
        _pictureWaits.Clear();
        RestClipThings();
        foreach (var person in _people.Values.Where(IsInstanceValid)) person.TalkOver();
        _talk = null;
        // Before anyone sets out for home from the place where the moment wants them.
        if (_moments.FirstOrDefault(moment => moment.IsOn(State)) is { } next && next != _moment) RunMoment(atOnce: false);
    }

    /// <summary>The one talked to, for the dialogue camera. A thing does not widen the view.</summary>
    private IEnumerable<Vector3> TalkerInFrame()
    {
        if (_talk?.Person is { Actor: not null } person && IsInstanceValid(person)) yield return person.GlobalPosition + person.FrameOffset;
    }

    /// <summary>Count a step as done. What it swaps changes at once; the rest follows once the party is free (<see cref="SettleSteps"/>).</summary>
    public void MarkStep(string step)
    {
        if (!State.MarkStep(step)) return;
        ShowSwaps();
        GiveLantern();
    }

    private void ShowSwaps()
    {
        foreach (var swap in _swaps) swap.Show(State);
        foreach (var thing in _things) thing.Show(State);
    }
}
