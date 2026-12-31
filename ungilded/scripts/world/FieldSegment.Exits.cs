using System;
using Godot;

namespace Ungilded.World;

/// <summary>What an exit and a story spot of a field do once the leader uses them. Both do nothing while the
/// party is held or moving (<see cref="Blocked"/>); a spot walked into then plays once the party is
/// free again, if the leader still stands on it.</summary>
public partial class FieldSegment
{
    /// <summary>Screen id, spot id, kind, beat id.</summary>
    public event Action<string, string, StorySpotKind, string>? SpotTriggered;

    /// <summary>"screen:exit" of the exit that leaves the field.</summary>
    public event Action<string>? SegmentLeft;

    /// <summary>Screen id and exit id of a shut way-out exit the leader pressed E on.</summary>
    public event Action<string, string>? LeaveRefused;

    /// <summary>The player used a save point while the party was free.</summary>
    public event Action? SaveUsed;

    /// <summary>A roamer touched the leader; the fight it rolled.</summary>
    public event Action<Content.FieldEncounter>? RoamerTouched;

    /// <summary>True once the host lets the party leave the field. Until then a way-out exit shows
    /// no cue and does nothing.</summary>
    public bool LeaveOpen { get => Interactions.LeaveOpen; set => Interactions.LeaveOpen = value; }

    /// <summary>True while the host wants the key cue over a shut way-out exit, so E there can be
    /// answered (<see cref="LeaveRefused"/>) instead of looking dead.</summary>
    public bool ShutExitsSpeak { get => Interactions.ShutExitsSpeak; set => Interactions.ShutExitsSpeak = value; }

    private void OnSpotEntered(StorySpot spot, StorySpotKind kind, string beat)
    {
        if (!Interactions.CanPlay(spot)) return;
        // One press works one thing, the one the cue shows over.
        if (spot.IsExamined && (Interactions.PressSpent || Interactions.KeyTarget() != spot)) return;
        if (Blocked)
        {
            // An examine press while blocked is dropped; a spot walked onto plays once the party is free.
            if (!spot.IsExamined) Interactions.Defer(spot);
            return;
        }
        if (spot.IsExamined) Interactions.SpendPress();
        if (kind == StorySpotKind.Talk)
        {
            Talk.TalkTo(spot);
            return;
        }
        if (kind == StorySpotKind.Save)
        {
            Interactions.UseSavePoint(spot);
            SaveUsed?.Invoke();
            return;
        }
        if (MadeRooms?.Repeats(spot.ScreenId, spot.Id) != true) MarkPlayed(spot.ScreenId, spot.Id);
        MarkStep(beat);
        if (kind == StorySpotKind.Chest)
        {
            Interactions.OpenChest(spot);
            Audio.SoundBoard.Instance?.Play("chest");
        }
        bool lever = Rules.WorksGate(spot);
        if (lever)
        {
            Gates.PullLever(spot, Gates.LeverPullSeconds);
            Audio.SoundBoard.Instance?.Play("lever");
            Audio.SoundBoard.Instance?.Play("sluice");
            Water.OpenSluice(spot, Water.FillSeconds);
        }
        string taken = Stage.Look?.Dressing?.PickUp(beat) ?? "";
        if (taken.Length > 0) Audio.SoundBoard.Instance?.Play("pickup");
        Cue.Answer(spot, lever ? Gates.LeverText : taken);
        GD.Print($"[FieldSegment] spot {spot.ScreenId}:{spot.Id} {kind} -> {beat}");
        SpotTriggered?.Invoke(spot.ScreenId, spot.Id, kind, beat);
    }

    /// <summary>Play the contact spots entered while the party was blocked, if the leader still
    /// stands on them.</summary>
    private void PlayDeferredSpots()
    {
        foreach (var spot in Interactions.TakeDeferred())
            if (IsInstanceValid(spot) && spot.LeaderInside) OnSpotEntered(spot, spot.Kind, spot.BeatId);
        Talk.StartStanding();
    }

    private void OnExitUsed(ScreenExit exit)
    {
        if (Blocked || Talk.Talking) return;
        if (exit.Trigger == ExitTrigger.Interact)
        {
            if (Interactions.PressSpent || Interactions.KeyTarget() is { } target && target != exit) return;
            Interactions.SpendPress();
        }
        string screen = Floor.ExitScreen[exit];
        if (!Floor.Links.TryGetValue((screen, exit.Id), out var link))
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
        if (Rules.IsGated(screen, exit.Id) && !Gates.Unlock(screen, exit.Id))
        {
            if (Gates.IsNewPush(screen, exit.Id)) RefuseGate(screen, exit.Id, exit.GlobalPosition);
            return;
        }
        if (Gates.WaitsForLines) return;
        if (MadeRooms?.ShutText(screen, exit.Id) is { } shut)
        {
            Cue.ShowLabel(shut, exit.GlobalPosition);
            return;
        }
        if (link.Kind != SegmentLinkKind.Seam) State.UsedExits.Add((screen, exit.Id));
        Take(link, screen, exit);
    }

    private void Take(SegmentLink link, string screen, ScreenExit exit)
    {
        switch (link.Kind)
        {
            case SegmentLinkKind.Leave:
                SegmentLeft?.Invoke($"{screen}:{exit.Id}");
                break;
            case SegmentLinkKind.Jump:
                RunMove(() => JumpAsync(link.ToScreen, link.ToExit));
                break;
            case SegmentLinkKind.Climb:
                Rules.PassThrough(link.ToScreen, link.ToExit);
                if (!Dressing.IsRoad(screen, exit)) Audio.SoundBoard.Instance?.Play("ladder");
                RunMove(() => Dressing.IsRoad(screen, exit) ? WalkRoad(link) : _transition.ClimbAsync(link.ToScreen, link.ToExit));
                break;
            case SegmentLinkKind.Doorway:
                RunMove(() => MadeRooms != null ? EnterRoom(link.ToScreen, link.ToExit) : GoThrough(exit.Door, link));
                break;
        }
    }

    private void OnRoamerTouched(FieldRoamer roamer)
    {
        if (Blocked || Roamers.PendingFight != null) return;
        if (RoamerTouched == null)
        {
            GD.PushWarning($"[FieldSegment] roamer {roamer.ScreenId}:{roamer.Id} touched the party; no host fights it (the field runs on its own, not under the Prologue).");
            return;
        }
        RoamerTouched.Invoke(Roamers.Commit(roamer, Rooms.DayShown));
    }

    /// <summary>Say over the save point whether the run was saved.</summary>
    public void ShowSaved(bool saved)
    {
        Cue.ShowLabel(saved ? "Saved" : "Not saved");
        if (saved) Interactions.PlaySaved();
    }
}
