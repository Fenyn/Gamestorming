using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>People who are on the map for one talk, put there by the host after the map was built.</summary>
public partial class FieldSegment
{
    private readonly List<WardPerson> _guests = new();

    /// <summary>Take in the people of <paramref name="scene"/>, so that stage cues and the talk camera find them.</summary>
    public void Welcome(Node3D scene)
    {
        foreach (var person in GetTree().GetNodesInGroup(WardPerson.Group).OfType<WardPerson>().Where(scene.IsAncestorOf))
        {
            person.GlobalPosition = person.GlobalPosition with { Y = Ground.HeightAt(person.GlobalPosition) };
            _guests.Add(person);
            _figures.Add(person);
        }
    }

    /// <summary>Put someone on a map of the built floor, as if its landmark scene had them. They go with the floor.</summary>
    public void TakeIn(string screen, WardPerson person)
    {
        _screens[screen].AddChild(person);
        WirePerson(screen, person);
    }

    /// <summary>Take someone of the maps away again.</summary>
    public void SendOff(WardPerson person) => RemovePerson(person);

    /// <summary>Forget the guests and free everyone behind the leader, who goes on alone. The host frees the guests' scene.</summary>
    public void PartWays()
    {
        _figures.RemoveAll(_guests.Contains);
        _guests.Clear();
        foreach (var follower in _followers) follower.QueueFree();
        _followers.Clear();
        Companion = null;
        FollowerScene = null;
        HeroIds = HeroIds.Take(1).ToArray();
    }
}
