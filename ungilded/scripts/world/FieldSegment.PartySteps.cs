using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>What the story steps change about the party of a <see cref="FieldSegment"/>: when the follower joins, when the lantern
/// is in its bearer's hand and when the first key item shows. A field that names no step has them all from the start.</summary>
public partial class FieldSegment
{
    /// <summary>The step at which the follower joins the leader. Empty: from the start.</summary>
    [Export] public string FriendJoinsAfter { get; set; } = "";

    /// <summary>The step at which the scripted lantern shows. Empty: from the start.</summary>
    [Export] public string LanternAfter { get; set; } = "";

    /// <summary>People and creatures throw shadows from the lantern, which burns with the three values below. Off: the lantern as its scene has it.</summary>
    [Export] public bool LanternThrowsFigures { get; set; }
    [Export] public float LanternEnergy { get; set; } = 2.8f;
    [Export] public float LanternFalloff { get; set; } = 0.7f;
    [Export] public float LanternLift { get; set; } = 0.9f;

    /// <summary>What the leader carries in the hand between two steps (<see cref="HandCarry"/>).</summary>
    [Export] public Godot.Collections.Array<PackedScene> Carries { get; set; } = new();

    private HandCarry[] _carries = [];

    private void GiveCarries(PartyWalker walker)
    {
        if (walker.Actor?.Sprite is not { } body) return;
        _carries = Carries.Select(scene => scene.Instantiate<HandCarry>()).ToArray();
        foreach (var carry in _carries) carry.Bind(body, State);
    }

    /// <summary>The step at which the menu lists the key items a run starts with. Empty: from the start.</summary>
    [Export] public string KeyItemsAfter { get; set; } = "";

    /// <summary>The party has the key items a run starts with.</summary>
    public bool KeyItemsGiven => State.StepDone(KeyItemsAfter);

    /// <summary>The follower is with the party.</summary>
    public bool Together => State.StepDone(FriendJoinsAfter);

    private bool LanternGiven => State.StepDone(LanternAfter);

    /// <summary>True for a hero drawn on the map who walks with the party by now.</summary>
    private bool HasJoined(StringName hero) => !hero.IsEmpty && Together;

    /// <summary>Metres the party keeps from the people on the map when it is set down.</summary>
    [Export] public float ClearOfPeople { get; set; } = 0.8f;

    private bool IsTaken(Vector3 at) => LiveFigures.Any(f => f.IsVisibleInTree() && Flat(f.GlobalPosition - at).Length() < ClearOfPeople);

    /// <summary>Take the follower into the party. The caller places it.</summary>
    private void AddCompanion(Follower follower, PartyWalker walker)
    {
        follower.Target = walker;
        follower.Ground = Ground;
        follower.Taken = IsTaken;
        Party.AddChild(follower);
        Companion = follower;
        _followers.Add(follower);
        PoseCompanion(atOnce: true);
        if (follower.Actor is not { } bearer) return;
        bearer.Lantern.Carried = LanternGiven;
        bearer.Lantern.Lit = LanternLit;
        bearer.Lantern.LightsRoom = LanternLit;
        bearer.Lantern.SpareHeroes();
        if (LanternThrowsFigures) bearer.Lantern.ThrowFigures(new(LanternEnergy, LanternFalloff, LanternLift));
    }

    /// <summary>Bring the field up to the steps done while the party was held. It runs as the party is given back.</summary>
    private void SettleSteps()
    {
        if (State.Steps == null) return;
        JoinCompanion();
        GiveLantern();
        foreach (var person in _people.Values) person.MoveOn(State, atOnce: false);
        RunMoment(atOnce: false);
    }

    private void GiveLantern()
    {
        foreach (var actor in _people.Values.Select(person => person.Actor).Append(Companion?.Actor))
            if (actor != null) actor.Lantern.Carried = LanternGiven;
        foreach (var carry in _carries.Where(IsInstanceValid)) carry.Follow(State);
    }

    /// <summary>The hero drawn on the map becomes the follower on the spot, and walks up to the leader.</summary>
    private void JoinCompanion()
    {
        if (Companion != null || !Together || Walker == null || FollowerScene == null) return;
        var follower = FollowerScene.Instantiate<Follower>();
        AddCompanion(follower, Walker);
        if (_people.Values.FirstOrDefault(person => person.HeroId == follower.HeroId) is not { } figure)
        {
            follower.PlaceBehind(Walker);
            return;
        }
        follower.Teleport(figure.GlobalPosition);
        follower.Face(figure.Actor?.Facing ?? figure.Facing);
        RemovePerson(figure);
        follower.CatchUp();
    }
}
