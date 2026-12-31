using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>What a talk moves on the map: the things people put down and pick up (<see cref="StepThing"/>), and the party's walk to a <see cref="TalkMark"/>.</summary>
public partial class FieldActors
{
    private readonly List<StepThing> _things = new();
    private readonly List<TalkMark> _marks = new();
    private readonly Dictionary<Node3D, Action> _arrivals = new();

    /// <summary>Show what lies on the maps by the story steps done so far.</summary>
    internal void ShowThings()
    {
        foreach (var thing in _things) thing.Show(State);
    }

    public bool ShowThing(StringName id, bool shows)
    {
        var found = _things.Where(thing => thing.ThingId == id).ToList();
        foreach (var thing in found) thing.Visible = shows;
        return found.Count > 0;
    }

    public bool WalkToMark(StringName id, StringName mark, Action arrived, StringName? walk = null, float walkSpeed = 0f)
    {
        if (_marks.FirstOrDefault(m => m.MarkId == mark) is not { } place) return false;
        if (ActorNode(id) is WardPerson { Actor: not null } person)
        {
            person.WalkIn(place.GlobalPosition, place.Facing, arrived, walk ?? "", walkSpeed);
            return true;
        }
        if (ActorNode(id) is not (PartyWalker or Follower)) return false;
        var hero = ActorNode(id)!;
        if (hero is Follower { Posted: true } posted) posted.LeavePost();
        if (WalkTo(hero, place.GlobalPosition, place.Facing, walkSpeed > 0f ? walkSpeed : null, offFloor: place.OffFloor)) _arrivals[hero] = arrived;
        else
        {
            GD.PushWarning($"[FieldSegment] {id} has no clear floor to {mark}.");
            Turn(hero, place.Facing);
            arrived();
        }
        return true;
    }

    public float WalkSeconds(StringName id) => ActorNode(id) is WardPerson person ? person.WaySeconds :
        ActorNode(id) is { } hero && Walks(hero) ? MetresLeft(hero) / _party.Walker!.WalkSpeed : 0f;

    public void PlayAfter(float seconds, Action then)
    {
        if (seconds <= 0f)
        {
            then();
            return;
        }
        var talk = Talk;
        int act = _act;
        _later++;
        GetTree().CreateTimer(seconds).Timeout += () =>
        {
            if (!IsInstanceValid(this) || act != _act) return;
            _later--;
            if (IsInsideTree() && talk == Talk) then();
        };
    }

    private void Arrived(Node3D hero)
    {
        if (_arrivals.Remove(hero, out var then)) then();
    }

    internal void FreeThings()
    {
        _things.Clear();
        _marks.Clear();
        _arrivals.Clear();
        _runs.Clear();
        _pictureWaits.Clear();
        _clipThings.Clear();
    }
}
