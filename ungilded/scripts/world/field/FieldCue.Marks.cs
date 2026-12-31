using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>Marks what the interact key works on in the room the party is in, from across the room.</summary>
public partial class FieldCue
{
    /// <summary>Mark the usable things of a room before the party is near. Off where a map has things to come upon.</summary>
    [Export] public bool MarksThings { get; set; }

    /// <summary>Seconds between two looks at what can be used.</summary>
    [Export] public float MarkSeconds { get; set; } = 0.2f;

    /// <summary>Metres over the floor the pointer stands where there is nothing to light.</summary>
    [Export] public float PlainMarkHeight { get; set; } = 0.5f;

    private readonly Dictionary<Node3D, CueMark> _farMarks = new();
    private double _markWait;

    internal void KeepMarks(double delta, bool talking)
    {
        if (!MarksThings || _cue == null) return;
        if (_hold.Blocked || talking)
        {
            ForgetMarks();
            return;
        }
        _markWait -= delta;
        if (_markWait > 0) return;
        _markWait = MarkSeconds;
        var areas = Usable().ToList();
        foreach (var gone in _farMarks.Keys.Except(areas).ToList()) _farMarks.Remove(gone);
        foreach (var area in areas)
            if (!_farMarks.TryGetValue(area, out var mark) || IsStale(mark)) _farMarks[area] = MarkOf(area);
        _cue.Mark(_farMarks.Values.ToList());
    }

    private void ForgetMarks()
    {
        _markWait = 0;
        if (_farMarks.Count == 0) return;
        _farMarks.Clear();
        _cue?.Mark(Array.Empty<CueMark>());
    }

    /// <summary>What gives or does something in this room now. People and things that only get a line are left out, and so is a
    /// gate that is still locked.</summary>
    private IEnumerable<Node3D> Usable() =>
        _floor.Spots.Where(spot => spot.ScreenId == _floor.ActiveScreen && spot.IsExamined && !spot.LookOnly && _interactions.CanPlay(spot) && !_people.ByReach.ContainsKey(spot)).Cast<Node3D>()
            .Concat(_floor.ExitScreen.Where(pair => pair.Value == _floor.ActiveScreen && pair.Key.Trigger == ExitTrigger.Interact && !_interactions.Silent(pair.Key) && !_rules.IsGated(pair.Value, pair.Key.Id)).Select(pair => pair.Key));

    /// <summary>True once the models of a mark are gone, or the host has given its spot others.</summary>
    private static bool IsStale(CueMark mark) =>
        mark.Things.Any(thing => !IsInstanceValid(thing) || !thing.IsVisibleInTree())
        || mark.Over is StorySpot { LitThings.Length: > 0 } spot && !mark.Things.SequenceEqual(spot.LitThings);

    private CueMark MarkOf(Node3D area)
    {
        var things = CueThings(area);
        return new CueMark(area, things, MarkPoints(area, things));
    }

    private Vector3[] MarkPoints(Node3D area, IReadOnlyList<GeometryInstance3D> things)
    {
        if (things.Count == 0) return new[] { area is StorySpot { CueHeight: 0f } ? CueFloor(area) + Vector3.Up * PlainMarkHeight : PlainCueAt(area) };
        if (things[0] is Combat.BillboardSpriteAnimator sprite) return new[] { sprite.GetParent<Node3D>().GlobalPosition + Vector3.Up * sprite.BodyHeight };
        if (area is ScreenExit && things.Select(DrawnModels.WorldBox).Aggregate((all, next) => all.Merge(next)).Size.Y > CueTallest) return new[] { CueFloor(area) + CueRise(area) };
        return CueMark.Corners(things);
    }
}
