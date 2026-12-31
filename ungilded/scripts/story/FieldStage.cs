using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.World;

namespace Ungilded.Story;

/// <summary>A <see cref="FieldSegment"/> scene as a Field beat's stage: relays its story spots and its
/// way out, holds the party (<see cref="FieldSegment.Held"/>) while a triggered beat plays, and parks the segment
/// through <see cref="FieldSegment.SuspendAsync"/> and <see cref="FieldSegment.ResumeAsync"/>. Story
/// packs, the contact before a fight and the field's cue actors are the segment's own
/// (FieldRoamers.Packs.cs, FieldFraming.cs, FieldActors.cs).</summary>
public sealed class FieldStage : IFieldStage
{
    public FieldSegment Segment { get; }

    public event Action<string>? Triggered;
    public event Action? Left;
    public event Action? LeaveRefused;
    public event Action<Ungilded.Content.FieldEncounter>? Fought;
    public event Action<string, string>? GateRefused;
    public event Action<string, string>? GateUnlocked;

    public bool ShutExitsSpeak { set => Segment.ShutExitsSpeak = value; }

    private FieldStage(FieldSegment segment)
    {
        Segment = segment;
        segment.SpotTriggered += (_, _, _, beat) => Triggered?.Invoke(beat);
        segment.SegmentLeft += _ => Left?.Invoke();
        segment.LeaveRefused += (_, _) => LeaveRefused?.Invoke();
        segment.RoamerTouched += encounter => Fought?.Invoke(encounter);
        segment.GateRefused += (screen, exit) => GateRefused?.Invoke(screen, exit);
        segment.Gates.OpensAfterLines = true;
        segment.Gates.GateUnlocked += (screen, exit) => GateUnlocked?.Invoke(screen, exit);
    }

    public void Beaten(Ungilded.Content.FieldEncounter encounter) => Segment.Roamers.ClearRoamer(encounter);

    /// <summary>Instance <paramref name="scene"/> under <paramref name="parent"/> with the party one
    /// tile in from <paramref name="screen"/>:<paramref name="exit"/> and the run's
    /// <paramref name="state"/>. An empty screen keeps the scene's own start. With
    /// <paramref name="buildsLater"/> the caller runs <see cref="FieldSegment.Building"/>.</summary>
    public static FieldStage Open(PackedScene scene, Node parent, WorldState state, string screen, string exit, bool buildsLater = false)
    {
        var segment = scene.Instantiate<FieldSegment>();
        segment.BuildsLater = buildsLater;
        segment.State = state;
        if (screen.Length > 0)
        {
            segment.StartScreen = screen;
            segment.StartExit = exit;
        }
        parent.AddChild(segment);
        return new FieldStage(segment);
    }

    /// <summary>The story packs whose fights the start skipped are gone, and the party stands where a
    /// walk onto the start's spot stops it.</summary>
    public void StartAt(string start, IReadOnlyCollection<string> played, bool fightAhead)
    {
        foreach (var screen in Segment.Definitions)
            foreach (var spot in screen.Spots)
                if (spot.BeatId == start || played.Contains(spot.BeatId)) Segment.MarkPlayed(screen.Layout.Name, spot.Id);
        foreach (var beat in played)
            if (beat != start) Segment.Roamers.ClearPacks(beat);
        Segment.People.LeaveBeatsBehind(played.Where(beat => beat != start).ToHashSet());
        if (!fightAhead) Segment.Scenes.StoryFightOver(start);
        Segment.StandAt(start);
        // A start at a beat that takes something from a body plays it next, and its lines take the item.
        Segment.SetLooted(keepFor: start);
    }

    public void CloseSpots(IReadOnlyCollection<string> triggers)
    {
        foreach (var screen in Segment.Definitions)
            foreach (var spot in screen.Spots)
                if (triggers.Contains(spot.BeatId)) Segment.MarkPlayed(screen.Layout.Name, spot.Id);
    }

    public void OpenLeave() => Segment.LeaveOpen = true;

    public void Hold() => Segment.Held = true;

    public void HandBack()
    {
        Segment.Scenes.CloseScene();
        Segment.Held = false;
    }

    public void FrameDialogue(bool waiting = false) => Segment.Framing.FrameDialogue(waiting);

    public bool FrameSoftly() => Segment.Framing.FrameSoftly();

    public Task SettleSoftlyAsync() => Segment.Framing.SettleSoftlyAsync();

    public float? TextTop { set => Segment.Camera.TextTop = value; }

    public void FrameTalk(bool close) => Segment.Framing.FrameTalk(close);

    public void FrameQuiet(float metres) => Segment.Framing.FrameQuiet(metres);

    public void FrameClose(float metres, double seconds) => Segment.Framing.FrameClose(metres, seconds);

    public void ReleaseDialogue() => Segment.Framing.ReleaseDialogue();

    public Task StepOutAsync(string trigger) => Segment.Roamers.StepOutPacks(trigger);

    public Task StandForAsync(string trigger) => Segment.Scenes.StandForAsync(trigger);

    public Task PlayOutAsync() => Segment.Scenes.PlayOutAsync();

    public Task ContactAsync(Ungilded.Content.FieldEncounter fight) => Segment.Framing.ContactAsync(fight);

    public Task ContactAsync(string trigger) => Segment.Framing.ContactAsync(trigger);

    public void StoryFightWon(string trigger, Ungilded.Content.WaveFightEnd? end) => Segment.Scenes.StoryFightOver(trigger, end);

    public Cutscene.IFieldCast? Cast => Segment.Cast;

    public IReadOnlyDictionary<int, (float X, float Z)> FightPlaces(string trigger) => Segment.Scenes.FightPlaces(trigger);

    public Task SuspendAsync(bool keep = false)
    {
        Segment.PartyHp?.HideNow();
        return Segment.SuspendAsync(keep);
    }

    public Task ResumeAsync() => Segment.ResumeAsync();

    public void ShowParty(IReadOnlyList<HeroHealth> heroes, bool show)
    {
        if (Segment.PartyHp is not { } rows) return;
        rows.SetHeroes(heroes);
        if (show) rows.ShowFor();
    }

    public bool Together => Segment.Party.Together;

    public Task GatherAsync(string trigger) => Segment.Talk.GatherAsync(trigger);

    public TalkEntry? BeginTalk(string trigger) => Segment.Talk.BeginTalk(trigger);

    public Task TurnBackAsync() => Segment.Talk.TurnBackAsync();

    public void EndTalk()
    {
        if (GodotObject.IsInstanceValid(Segment)) Segment.Talk.EndTalk();
    }

    public void MarkStep(string step) => Segment.MarkStep(step);

    public void Close()
    {
        if (!GodotObject.IsInstanceValid(Segment)) return;
        Segment.GetParent()?.RemoveChild(Segment);
        Segment.QueueFree();
    }
}
