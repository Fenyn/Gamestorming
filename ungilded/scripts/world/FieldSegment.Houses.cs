using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>Tells the houses of a town (<see cref="HouseCutaway"/>) where the party and the townsfolk are.</summary>
public partial class FieldSegment
{
    private readonly List<HouseCutaway> _houses = new();

    private void WireHouses()
    {
        _houses.Clear();
        _houses.AddRange(_screens.Values.SelectMany(screen => screen.FindChildren("*", nameof(Node3D), owned: false).OfType<HouseCutaway>()));
        foreach (var houses in _houses) houses.Share(_overhead);
    }

    private void KeepHouses()
    {
        if (_houses.Count == 0 || _leader == null) return;
        var leader = _leader.GlobalPosition;
        var party = PartyBodies().ToList();
        var townsfolk = _people.Values.Where(person => person.Visible).ToList();
        float turnLeft = GetViewport().GetCamera3D() == Camera.Camera ? Camera.TurnLeft : 0f;
        foreach (var houses in _houses.Where(IsInstanceValid))
        {
            houses.SetParty(leader, _moving, turnLeft);
            houses.SetFigures(party, townsfolk);
        }
    }

    private IEnumerable<Node3D> PartyBodies() => new Node3D?[] { _leader, Walker }.Concat(_followers).OfType<Node3D>().Distinct();
}
