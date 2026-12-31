using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>Tells the houses of a town (<see cref="HouseCutaway"/>) where the party and the townsfolk are.</summary>
public partial class FieldOverhead
{
    private readonly List<HouseCutaway> _houses = new();

    private void WireHouses()
    {
        _houses.Clear();
        _houses.AddRange(_floor.Screens.Values.SelectMany(screen => screen.FindChildren("*", nameof(Node3D), owned: false).OfType<HouseCutaway>()));
        foreach (var houses in _houses) houses.Share(_overhead);
    }

    internal void KeepHouses()
    {
        if (_houses.Count == 0 || _party.Leader == null) return;
        var leader = _party.Leader.GlobalPosition;
        var party = PartyBodies().ToList();
        var townsfolk = _people.ByReach.Values.Where(person => person.Visible).ToList();
        float turnLeft = GetViewport().GetCamera3D() == Camera.Camera ? Camera.TurnLeft : 0f;
        foreach (var houses in _houses.Where(IsInstanceValid))
        {
            houses.SetParty(leader, _hold.Moving, turnLeft);
            houses.SetFigures(party, townsfolk);
        }
    }

    private IEnumerable<Node3D> PartyBodies() => new Node3D?[] { _party.Leader, _party.Walker }.Concat(_party.Followers).OfType<Node3D>().Distinct();
}
