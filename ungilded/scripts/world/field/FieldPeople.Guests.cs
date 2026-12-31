using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>People who are on the map for one talk, put there by the host after the map was built.</summary>
public partial class FieldPeople
{
    private readonly List<WardPerson> _guests = new();

    internal IReadOnlyList<WardPerson> Guests => _guests;

    /// <summary>Take in the people of <paramref name="scene"/>, so that stage cues and the talk camera find them.</summary>
    public void Welcome(Node3D scene)
    {
        foreach (var person in GetTree().GetNodesInGroup(WardPerson.Group).OfType<WardPerson>().Where(scene.IsAncestorOf))
        {
            person.GlobalPosition = person.GlobalPosition with { Y = _floor.Ground.HeightAt(person.GlobalPosition) };
            _guests.Add(person);
            _figures.Add(person);
        }
    }

    /// <summary>Put someone on a map of the built floor, as if its landmark scene had them. They go with the floor.</summary>
    public void TakeIn(string screen, WardPerson person)
    {
        _floor.Screens[screen].AddChild(person);
        WirePerson(screen, person);
    }

    /// <summary>Take someone of the maps away again.</summary>
    public void SendOff(WardPerson person) => RemovePerson(person);

    /// <summary>Forget the guests. The host frees their scene.</summary>
    public void Dismiss()
    {
        _figures.RemoveAll(_guests.Contains);
        _guests.Clear();
    }

    /// <summary><see cref="Dismiss"/>, and free everyone behind the leader, who goes on alone.</summary>
    public void PartWays()
    {
        Dismiss();
        _party.GoAlone();
    }
}
