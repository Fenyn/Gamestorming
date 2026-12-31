using System;
using System.Collections.Generic;
using Godot;
using Ungilded.Terrain;

namespace Ungilded.World;

/// <summary>The exits and story spots of a <see cref="FieldSegment"/>: which one the interact key works, which can still play, and
/// what they have been emptied of. What using one does is up to the segment.</summary>
public partial class FieldInteractions : Node
{
    private FieldInputs _inputs = null!;
    private PartyHold _hold = null!;
    private BuiltFloor _floor = null!;
    private FieldParty _party = null!;
    private FieldDressing _dressing = null!;
    private FieldPeople _people = null!;
    private Func<Node3D?> _shown = null!;

    /// <param name="shown">The target that is marked on screen now, or null.</param>
    internal void Wire(FieldInputs inputs, PartyHold hold, BuiltFloor floor, FieldParty party, FieldDressing dressing, FieldPeople people, Func<Node3D?> shown)
    {
        _inputs = inputs;
        _hold = hold;
        _floor = floor;
        _party = party;
        _dressing = dressing;
        _people = people;
        _shown = shown;
    }

    private TerrainStage Stage => _inputs.Stage;
    private WorldState State => _inputs.State;
    private IMadeRooms? MadeRooms => _inputs.MadeRooms;

    /// <summary>The leader pressed the key at an exit, or walked over one that needs none.</summary>
    internal event Action<ScreenExit>? ExitUsed;

    /// <summary>The same for a story spot or a person's reach, with its kind and beat id.</summary>
    internal event Action<StorySpot, StorySpotKind, string>? SpotEntered;

    /// <summary>The leader came into an area or left it.</summary>
    internal event Action<Node3D, bool>? Standing;

    /// <summary>Contact spots entered while the party was held or moving, to play once it is free.</summary>
    private readonly List<StorySpot> _deferredSpots = new();
    private ulong _examineFrame = ulong.MaxValue;

    /// <summary>True when the key press of this frame has already worked something.</summary>
    internal bool PressSpent => _examineFrame == Engine.GetProcessFrames();

    internal void SpendPress() => _examineFrame = Engine.GetProcessFrames();

    internal void Defer(StorySpot spot)
    {
        if (!_deferredSpots.Contains(spot)) _deferredSpots.Add(spot);
    }

    internal StorySpot[] TakeDeferred()
    {
        var waiting = _deferredSpots.ToArray();
        _deferredSpots.Clear();
        return waiting;
    }

    internal void DropDeferred() => _deferredSpots.Clear();

    /// <summary>True once the host lets the party leave the field. Until then a way-out exit shows
    /// no cue and does nothing.</summary>
    public bool LeaveOpen { get; set; }

    /// <summary>True while the host wants the key cue over a shut way-out exit, so E there can be
    /// answered (<see cref="FieldSegment.LeaveRefused"/>) instead of looking dead.</summary>
    public bool ShutExitsSpeak { get; set; }

    /// <summary>Seams and roads are walked across; ways out, jumps and climbs wait for the interact action.</summary>
    internal void WireExits()
    {

        foreach (var (id, screen) in _floor.Screens)
            foreach (var child in screen.Exits.GetChildren())
            {
                if (child is not ScreenExit exit) continue;
                exit.CollisionMask = _party.PartyLayers;
                exit.Trigger = _floor.Links.TryGetValue((id, exit.Id), out var link)
                        && (link.Kind == SegmentLinkKind.Seam || link.Kind == SegmentLinkKind.Doorway && MadeRooms != null)
                    || _dressing.IsRoad(id, exit)
                    ? ExitTrigger.Automatic
                    : ExitTrigger.Interact;
                if (_dressing.IsRoad(id, exit)) _dressing.SpanRoad(id, exit);
                exit.Used += used => ExitUsed?.Invoke(used);
                exit.LeaderStanding += RaiseStanding;
                SnapToFloor(exit);
                _floor.Add(id, exit);
            }
    }

    internal void WireSpots()
    {
        foreach (var (id, screen) in _floor.Screens)
            foreach (var child in screen.Spots.GetChildren())
            {
                if (child is not StorySpot spot) continue;
                spot.ScreenId = id;
                spot.CollisionMask = _party.PartyLayers;
                SnapToFloor(spot);
                AddSavePoint(spot);
                AddReach(spot);
            }
    }

    /// <summary>Take in an area the leader can use: a painted spot, or the reach of a person.</summary>
    internal void AddReach(StorySpot spot)
    {
        spot.Entered += (_, _, kind, beat) => SpotEntered?.Invoke(spot, kind, beat);
        spot.LeaderStanding += RaiseStanding;
        _floor.Add(spot);
    }

    private void RaiseStanding(Node3D area, bool inside) => Standing?.Invoke(area, inside);

    /// <summary>Stand an area on the floor at its own XZ, so its box covers a raised floor.</summary>
    private void SnapToFloor(Node3D area) =>
        area.GlobalPosition = area.GlobalPosition with { Y = _floor.Ground.HeightAt(area.GlobalPosition) };

    /// <summary>True until the spot plays.</summary>
    internal bool CanPlay(StorySpot spot) => !State.PlayedSpots.Contains((spot.ScreenId, spot.Id)) && _people.InOrder(spot) && _people.Answers(spot)
        && MadeRooms?.IsOpen(spot.ScreenId, spot.Id) != false;

    /// <summary>True for an exit whose map is not made yet.</summary>
    private bool LeadsNowhere(ScreenExit exit) => !_floor.Links.ContainsKey((_floor.ExitScreen[exit], exit.Id));

    /// <summary>True for an exit that leaves the field while the host keeps it shut.</summary>
    private bool LeaveShut(ScreenExit exit) =>
        !LeaveOpen && _floor.Links.TryGetValue((_floor.ExitScreen[exit], exit.Id), out var link) && link.Kind == SegmentLinkKind.Leave;
}
