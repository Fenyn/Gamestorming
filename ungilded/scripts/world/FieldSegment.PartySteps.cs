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

    /// <summary>The step at which the menu lists the key items a run starts with. Empty: from the start.</summary>
    [Export] public string KeyItemsAfter { get; set; } = "";

    /// <summary>The party has the key items a run starts with.</summary>
    public bool KeyItemsGiven => State.StepDone(KeyItemsAfter);

    /// <summary>The follower is with the party.</summary>
    public bool Together => State.StepDone(FriendJoinsAfter);

    private bool LanternGiven => State.StepDone(LanternAfter);

    /// <summary>True for a hero drawn on the map who walks with the party by now.</summary>
    private bool HasJoined(StringName hero) => !hero.IsEmpty && Together;

    /// <summary>Take the follower into the party. The caller places it.</summary>
    private void AddCompanion(Follower follower, PartyWalker walker)
    {
        follower.Target = walker;
        follower.Ground = Ground;
        Party.AddChild(follower);
        Companion = follower;
        _followers.Add(follower);
        PoseCompanion(atOnce: true);
        if (follower.Actor is not { } bearer) return;
        bearer.Lantern.Carried = LanternGiven;
        bearer.Lantern.Lit = LanternLit;
        bearer.Lantern.LightsRoom = LanternLit;
        bearer.Lantern.SpareHeroes();
    }

    /// <summary>Bring the field up to the steps done while the party was held. It runs as the party is given back.</summary>
    private void SettleSteps()
    {
        if (State.Steps == null) return;
        JoinCompanion();
        foreach (var actor in _people.Values.Select(person => person.Actor).Append(Companion?.Actor))
            if (actor != null) actor.Lantern.Carried = LanternGiven;
        foreach (var person in _people.Values) person.MoveOn(State, atOnce: false);
        RunMoment(atOnce: false);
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
