using System.Linq;
using Godot;

namespace Ungilded.World;

public partial class FieldPeople
{
    /// <summary>True for a hero drawn on the map who walks with the party by now.</summary>
    private bool HasJoined(StringName hero) => !hero.IsEmpty && _party.Together;

    /// <summary>Bring the field up to the steps done while the party was held. It runs as the party is given back.</summary>
    internal void SettleSteps()
    {
        if (State.Steps == null) return;
        JoinCompanion();
        GiveLantern();
        foreach (var person in _people.Values) person.MoveOn(State, atOnce: false);
        RunMoment(atOnce: false);
    }

    internal void GiveLantern()
    {
        foreach (var actor in _people.Values.Select(person => person.Actor).Append(_party.Companion?.Actor))
            if (actor != null) actor.Lantern.Carried = _party.LanternGiven;
        _party.FollowCarries();
    }

    /// <summary>The hero drawn on the map becomes the follower on the spot, and walks up to the leader.</summary>
    private void JoinCompanion()
    {
        if (_party.Companion != null || !_party.Together || _party.Walker == null || _party.FollowerScene == null) return;
        var follower = _party.FollowerScene.Instantiate<Follower>();
        _party.AddCompanion(follower, _party.Walker);
        if (_people.Values.FirstOrDefault(person => person.HeroId == follower.HeroId) is not { } figure)
        {
            follower.PlaceBehind(_party.Walker);
            return;
        }
        follower.Teleport(figure.GlobalPosition);
        follower.Face(figure.Actor?.Facing ?? figure.Facing);
        RemovePerson(figure);
        follower.CatchUp();
    }
}
