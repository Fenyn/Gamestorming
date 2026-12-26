using System.Linq;
using System.Collections.Generic;
using Godot;

namespace Ungilded.World;

/// <summary>The exits and story spots of a <see cref="FieldSegment"/>. Both do nothing while the
/// party is held or moving (<see cref="Blocked"/>); a spot walked into then plays once the party is
/// free again, if the leader still stands on it.</summary>
public partial class FieldSegment
{
    private readonly Dictionary<ScreenExit, string> _exitScreen = new();
    private readonly Dictionary<(string Screen, string Exit), ScreenExit> _exitNodes = new();
    private readonly Dictionary<(string Screen, string Exit), SegmentLink> _links = new();

    /// <summary>Contact spots entered while the party was held or moving, to play once it is free.</summary>
    private readonly List<StorySpot> _deferredSpots = new();
    private ulong _examineFrame = ulong.MaxValue;

    private FloorTransition _transition = null!;

    /// <summary>The run's field state: played spots and used exits. The host hands in the run's
    /// instance before the segment enters the tree; on its own the segment keeps its own.</summary>
    public WorldState State { get; set; } = new();

    /// <summary>True once the host lets the party leave the field. Until then a way-out exit shows
    /// no cue and does nothing.</summary>
    public bool LeaveOpen { get; set; }

    /// <summary>True while the host wants the key cue over a shut way-out exit, so E there can be
    /// answered (<see cref="LeaveRefused"/>) instead of looking dead.</summary>
    public bool ShutExitsSpeak { get; set; }

    /// <summary>Screen id and exit id of a shut way-out exit the leader pressed E on.</summary>
    public event System.Action<string, string>? LeaveRefused;

    /// <summary>Seconds the last climb took to free one floor and build the next.</summary>
    public double LastFloorBuildSeconds => _transition.LastBuildSeconds;

    /// <summary>Exits used this run, as screen and exit id.</summary>
    public IEnumerable<(string Screen, string Exit)> UsedExits => State.UsedExits;

    /// <summary>Spots that have played this run, as screen and spot id.</summary>
    public IEnumerable<(string Screen, string Spot)> PlayedSpots => State.PlayedSpots;

    /// <summary>Seams and roads are walked across; ways out, jumps and climbs wait for the interact action.</summary>
    private void WireExits()
    {
        foreach (var link in Plan.Links) _links[(link.FromScreen, link.FromExit)] = link;
        foreach (var (id, screen) in _screens)
            foreach (var child in screen.Exits.GetChildren())
            {
                if (child is not ScreenExit exit) continue;
                exit.CollisionMask = PartyLayers;
                exit.Trigger = _links.TryGetValue((id, exit.Id), out var link)
                        && (link.Kind == SegmentLinkKind.Seam || link.Kind == SegmentLinkKind.Doorway && MadeRooms != null)
                    || IsRoad(id, exit)
                    ? ExitTrigger.Automatic
                    : ExitTrigger.Interact;
                if (IsRoad(id, exit)) SpanRoad(id, exit);
                exit.Used += OnExitUsed;
                exit.LeaderStanding += OnStanding;
                SnapToFloor(exit);
                _exitScreen[exit] = id;
                _exitNodes[(id, exit.Id)] = exit;
            }
    }

    private void WireSpots()
    {
        foreach (var (id, screen) in _screens)
            foreach (var child in screen.Spots.GetChildren())
            {
                if (child is not StorySpot spot) continue;
                spot.ScreenId = id;
                spot.CollisionMask = PartyLayers;
                spot.Entered += (s, i, k, b) => OnSpotEntered(spot, k, b);
                spot.LeaderStanding += OnStanding;
                SnapToFloor(spot);
                AddSavePoint(spot);
                _spots.Add(spot);
            }
    }

    /// <summary>Stand an area on the floor at its own XZ, so its box covers a raised floor.</summary>
    private void SnapToFloor(Node3D area) =>
        area.GlobalPosition = area.GlobalPosition with { Y = Ground.HeightAt(area.GlobalPosition) };

    /// <summary>True until the spot plays.</summary>
    private bool CanPlay(StorySpot spot) => !State.PlayedSpots.Contains((spot.ScreenId, spot.Id)) && InOrder(spot) && Answers(spot)
        && MadeRooms?.IsOpen(spot.ScreenId, spot.Id) != false;

    private void OnSpotEntered(StorySpot spot, StorySpotKind kind, string beat)
    {
        if (!CanPlay(spot)) return;
        // One press works one thing, the one the cue shows over.
        if (spot.IsExamined && (_examineFrame == Engine.GetProcessFrames() || KeyTarget() != spot)) return;
        if (Blocked)
        {
            // An examine press while blocked is dropped; a spot walked onto plays once the party is free.
            if (!spot.IsExamined && !_deferredSpots.Contains(spot)) _deferredSpots.Add(spot);
            return;
        }
        if (spot.IsExamined) _examineFrame = Engine.GetProcessFrames();
        if (kind == StorySpotKind.Talk)
        {
            TalkTo(spot);
            return;
        }
        if (kind == StorySpotKind.Save)
        {
            _usedSavePoint = spot.GetChildren().OfType<SavePoint>().FirstOrDefault();
            SaveUsed?.Invoke();
            return;
        }
        if (MadeRooms?.Repeats(spot.ScreenId, spot.Id) != true) MarkPlayed(spot.ScreenId, spot.Id);
        MarkStep(beat);
        if (kind == StorySpotKind.Chest)
        {
            OpenChest(spot);
            Audio.SoundBoard.Instance?.Play("chest");
        }
        bool lever = WorksGate(spot);
        if (lever)
        {
            PullLever(spot, LeverPullSeconds);
            Audio.SoundBoard.Instance?.Play("lever");
            Audio.SoundBoard.Instance?.Play("sluice");
            OpenSluice(spot, FillSeconds);
        }
        string taken = Stage.Look?.Dressing?.PickUp(beat) ?? "";
        if (taken.Length > 0) Audio.SoundBoard.Instance?.Play("pickup");
        if (_cueOver == spot)
        {
            if (lever) ShowLabel(LeverText);
            else if (taken.Length > 0) ShowLabel(taken);
            else _cue?.Dismiss();
        }
        GD.Print($"[FieldSegment] spot {spot.ScreenId}:{spot.Id} {kind} -> {beat}");
        SpotTriggered?.Invoke(spot.ScreenId, spot.Id, kind, beat);
    }

    /// <summary>Play the contact spots entered while the party was blocked, if the leader still
    /// stands on them.</summary>
    private void PlayDeferredSpots()
    {
        var waiting = _deferredSpots.ToArray();
        _deferredSpots.Clear();
        foreach (var spot in waiting)
            if (IsInstanceValid(spot) && spot.LeaderInside) OnSpotEntered(spot, spot.Kind, spot.BeatId);
        StartStanding();
    }

    private void OnExitUsed(ScreenExit exit)
    {
        if (Blocked || _talk != null) return;
        if (exit.Trigger == ExitTrigger.Interact)
        {
            if (_examineFrame == Engine.GetProcessFrames() || KeyTarget() is { } target && target != exit) return;
            _examineFrame = Engine.GetProcessFrames();
        }
        string screen = _exitScreen[exit];
        if (!_links.TryGetValue((screen, exit.Id), out var link))
        {
            GD.Print($"[FieldSegment] exit {screen}:{exit.Id} leads to {exit.TargetScreen}, which is not in the segment.");
            return;
        }
        if (link.Kind == SegmentLinkKind.Leave && !LeaveOpen)
        {
            LeaveRefused?.Invoke(screen, exit.Id);
            return;
        }
        if (RefusedDoor(screen, exit)) return;
        if (IsGated(screen, exit.Id) && !Unlock(screen, exit.Id))
        {
            RefuseGate(screen, exit.Id, exit.GlobalPosition);
            return;
        }
        if (_opensAfter) return;
        if (MadeRooms?.ShutText(screen, exit.Id) is { } shut)
        {
            ShowLabel(shut, exit.GlobalPosition);
            return;
        }
        if (link.Kind != SegmentLinkKind.Seam) State.UsedExits.Add((screen, exit.Id));
        switch (link.Kind)
        {
            case SegmentLinkKind.Leave:
                SegmentLeft?.Invoke($"{screen}:{exit.Id}");
                break;
            case SegmentLinkKind.Jump:
                RunMove(() => JumpAsync(link.ToScreen, link.ToExit));
                break;
            case SegmentLinkKind.Climb:
                PassThrough(link.ToScreen, link.ToExit);
                if (!IsRoad(screen, exit)) Audio.SoundBoard.Instance?.Play("ladder");
                RunMove(() => IsRoad(screen, exit) ? WalkRoad(link) : _transition.ClimbAsync(link.ToScreen, link.ToExit));
                break;
            case SegmentLinkKind.Doorway:
                RunMove(() => MadeRooms != null ? EnterRoom(link.ToScreen, link.ToExit) : GoThrough(exit.Door, link));
                break;
        }
    }

    /// <summary>True for an exit whose map is not made yet.</summary>
    private bool LeadsNowhere(ScreenExit exit) => !_links.ContainsKey((_exitScreen[exit], exit.Id));

    /// <summary>True for an exit that leaves the field while the host keeps it shut.</summary>
    private bool LeaveShut(ScreenExit exit) =>
        !LeaveOpen && _links.TryGetValue((_exitScreen[exit], exit.Id), out var link) && link.Kind == SegmentLinkKind.Leave;
}
