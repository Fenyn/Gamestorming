using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Content;
using Ungilded.World;

namespace Ungilded.Story;

/// <summary>
/// The Field beat: the walkable field between story beats (contract: <c>engineering/screens.md</c>,
/// "Field beats"). The beats right after a Field beat that have a <see cref="PrologueBeat.Trigger"/>
/// belong to it. When a story spot fires with beat id X, every unplayed beat of the run whose
/// Trigger is X plays in list order with the party held: a dialogue over the live field, an
/// encounter on the parked combat scene between <see cref="IFieldStage.SuspendAsync"/> and
/// <see cref="IFieldStage.ResumeAsync"/>. A roamer the party touches (<see cref="IFieldStage.Fought"/>)
/// runs the same way through the runner's field methods, with no beat. A story spot's pack steps out
/// before the spot's first beat; both kinds of fight cut from the field through the shared lead-in
/// (PrologueDirector.LeadIn.cs); a line's stage cues play on the field's actors
/// (PrologueDirector.FieldCues.cs). Then the player has the party again. A beat with
/// <see cref="PrologueBeat.EndsField"/> closes the field and the director goes on after the run;
/// a way out of the field ends the Prologue.
/// </summary>
public partial class PrologueDirector
{
    /// <summary>The field a Field beat instances. Empty plays the triggered beats in list order
    /// with <see cref="ScriptedFieldStage"/>, for headless runs.</summary>
    [Export] public PackedScene? FieldScene { get; set; }

    /// <summary>Fires as a Field beat opens its stage.</summary>
    public event Action<IFieldStage>? FieldOpened;

    /// <summary>The open field, or null.</summary>
    public IFieldStage? LiveField { get; private set; }

    private PrologueBeat? _liveBeat;

    /// <summary>The run's field state (played spots, used exits). <see cref="RunAsync"/> starts a new
    /// one, and every field the run opens shares it.</summary>
    public WorldState World { get; private set; } = new();

    /// <summary>The sequence whose skipped stage cues were already logged.</summary>
    private DialogueSequence? _cuesLogged;

    /// <summary>The sequence playing over the field, or null.</summary>
    private DialogueSequence? _fieldSequence;

    /// <summary>True for a beat the running mode leaves out.</summary>
    private bool Skips(PrologueBeat beat) => beat.TutorialOnly && !Runner.Scripted || beat.OutsideWalls && Runner.Scripted || OtherOpening(beat);

    /// <summary>The Field beat that owns beat <paramref name="index"/>, or -1.</summary>
    private int FieldOwning(int index)
    {
        int i = index;
        while (i > 0 && i < Beats.Count && Beats[i].Trigger.Length > 0) i--;
        return i < index && i < Beats.Count && Beats[i].Kind == BeatKind.Field ? i : -1;
    }

    /// <summary>The first beat after the Field beat <paramref name="field"/>'s triggered run.</summary>
    private int FieldRunEnd(int field)
    {
        int i = field + 1;
        while (i < Beats.Count && Beats[i].Trigger.Length > 0) i++;
        return i;
    }

    /// <summary>Play the Field beat <paramref name="field"/>. With <paramref name="from"/> past its
    /// first triggered beat (a jump), the beats before <paramref name="from"/> count as played and
    /// the rest of <paramref name="from"/>'s trigger plays at once. Returns the next beat to play:
    /// the first after the run, or past the end when the party left the field.</summary>
    private async Task<int> PlayField(int field, int from)
    {
        int end = FieldRunEnd(field);
        var played = new HashSet<int>(Enumerable.Range(field + 1, Math.Max(0, from - field - 1)));
        var skipped = Enumerable.Range(field + 1, end - field - 1).Where(i => Skips(Beats[i])).ToList();
        played.UnionWith(skipped);
        var (screen, exit) = FieldStart(field, from);
        var place = _place;
        _place = null;
        if (place != null) (screen, exit) = (place.Screen, place.Exit);

        // The intro may have built this field behind its last page (PrologueDirector.Intro.cs).
        var stage = await TakeIntroField(field, from);
        if (stage == null)
        {
            await Fade.FadeIn(BlackoutSeconds);
            await Fade.Darken(EndDarkenSeconds);
            FreeSet();
            if (_prepared != 0) Runner.Release(_prepared);
            _prepared = 0;
            stage = OpenField(field, end, played, screen, exit);
        }
        if (place != null) (stage as FieldStage)?.Segment.StandAt(place);
        // A field with no intro before it is what the loading screen waits for.
        _loaded.TrySetResult();
        WireSavePoints(stage);
        stage.CloseSpots(skipped.Select(i => Beats[i].Trigger)
            .Except(Enumerable.Range(field + 1, end - field - 1).Except(skipped).Select(i => Beats[i].Trigger)).ToHashSet());
        var pending = new Queue<string>();
        var fights = new Queue<FieldEncounter>();
        bool left = false, refused = false;
        string? gate = null;
        stage.Triggered += pending.Enqueue;
        stage.Fought += fights.Enqueue;
        stage.GateRefused += (screen, exit) => gate ??= GateTrigger(screen, exit);
        stage.GateUnlocked += (screen, exit) => gate ??= UnlockTrigger(screen, exit);
        stage.Left += () => left = true;
        var shut = Beats[field].ShutSequence;
        stage.ShutExitsSpeak = shut != null;
        stage.LeaveRefused += () => refused = shut != null;
        // A start past the field's first beats: their spots, and the jumped-to one, do not fire again.
        if (from > field + 1 && from < end)
        {
            string start = Beats[from].Trigger;
            bool fightAhead = Enumerable.Range(from, end - from)
                .Any(i => Beats[i].Trigger == start && Beats[i].Kind == BeatKind.Encounter);
            stage.StartAt(start, played.Select(i => Beats[i].Trigger).ToHashSet(), fightAhead);
        }
        LiveField = stage;
        _liveBeat = Beats[field];
        if (Beats[field].OutsideWalls) EnterOuterWorld();
        for (int i = field + 1; i < end; i++)
            if (Beats[i].Picture is { } ahead && !played.Contains(i)) PictureView.Prepare(ahead);
        FieldOpened?.Invoke(stage);
        _partyAfterFight = false;
        ShowParty(stage, false);
        ShowWardrobe();

        bool closed = false;
        try
        {
            stage.Hold();
            if (Beats[field].PartyAsleep && place == null && from <= field + 1) await WakeParty(stage, Beats[field].WakeSequence);
            else await Fade.FadeOut(BoardRevealSeconds);
            if (from > field + 1 && from < end)
                closed = await PlayTrigger(stage, Beats[from].Trigger, field, end, played);
            while (!closed)
            {
                if (!Fade.IsClear) await Fade.FadeOut(BoardRevealSeconds);
                stage.HandBack();
                ShowPartyAfterFight(stage);
                while (PartyMenuOpen || pending.Count == 0 && fights.Count == 0 && gate == null && !left && !refused)
                {
                    // A jump to another scene takes the director out of the tree; RunLogged drops this.
                    if (!IsInsideTree()) throw new OperationCanceledException();
                    await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
                }
                stage.Hold();
                if (refused)
                {
                    refused = false;
                    await PlayFieldLines(stage, shut!, near: true);
                    continue;
                }
                if (gate != null)
                {
                    string trigger = gate;
                    gate = null;
                    await PlayGateLines(stage, trigger);
                    continue;
                }
                if (pending.Count == 0 && fights.Count > 0)
                {
                    await PlayFieldFight(stage, fights.Dequeue());
                    continue;
                }
                if (pending.Count == 0) break;
                closed = await PlayTrigger(stage, pending.Dequeue(), field, end, played);
            }
        }
        finally
        {
            stage.Hold();
            if (IsInsideTree()) await Fade.FadeIn(BlackoutSeconds);
            if (closed && IsInsideTree()) await ToSignal(GetTree().CreateTimer(FieldEndBlackSeconds), SceneTreeTimer.SignalName.Timeout);
            if (stage is FieldStage { Segment: var closing }) World.LeftBeats.UnionWith(PlayedBeats(closing));
            stage.Close();
            LiveField = null;
        }
        return closed ? end : Beats.Count;
    }

    private IFieldStage OpenField(int field, int end, HashSet<int> played, string screen, string exit)
    {
        if (FieldScene != null) return FieldStage.Open(Beats[field].FieldScene ?? FieldScene, this, World, screen, exit);
        var triggers = Enumerable.Range(field + 1, end - field - 1)
            .Where(i => !played.Contains(i) && Beats[i].Kind != BeatKind.Gate)
            .Select(i => Beats[i].Trigger)
            .Distinct();
        GD.Print("[Prologue] no FieldScene: the triggered beats play in list order.");
        return new ScriptedFieldStage(triggers);
    }

    /// <summary>The start of the field for a run that begins at <paramref name="from"/>: the
    /// nearest beat at or before it, back to the Field beat, that names a start screen.</summary>
    private (string Screen, string Exit) FieldStart(int field, int from)
    {
        for (int i = Math.Min(from, Beats.Count - 1); i >= field; i--)
            if (Beats[i].StartScreen.Length > 0) return (Beats[i].StartScreen, Beats[i].StartExit);
        return ("", "");
    }

    /// <summary>Play every unplayed beat of the run whose trigger is <paramref name="trigger"/>.
    /// True when one of them ends the field.</summary>
    private async Task<bool> PlayTrigger(IFieldStage stage, string trigger, int field, int end, HashSet<int> played)
    {
        bool any = false;
        for (int i = field + 1; i < end; i++)
        {
            var beat = Beats[i];
            if (beat.Kind == BeatKind.Gate || beat.Trigger != trigger || !played.Add(i)) continue;
            // The spot's story pack steps out before its first beat plays.
            if (!any) await stage.StepOutAsync(trigger);
            any = true;
            BeatStarted?.Invoke(i, beat);
            await PlayFieldBeat(stage, i, beat);
            if (beat.Kind != BeatKind.Encounter) Fade.DropStill(StillFadeSeconds);
            if (!beat.EndsField) continue;
            stage.OpenLeave();
            return true;
        }
        if (any) return false;
        await stage.GatherAsync(trigger);
        if (stage.BeginTalk(trigger) is { } talk) return await PlayTalk(stage, talk, field, end, played);
        if (ChestLoots.TryGet(trigger, out var loot))
        {
            Runner.Grant(loot);
            await PlayFieldLines(stage, FoundLines(loot), near: true);
            return false;
        }
        GD.Print($"[Prologue] spot beat {trigger} plays no unplayed beat.");
        return false;
    }

    /// <summary>The trigger of the Gate beat that answers a shut exit.</summary>
    public static string GateTrigger(string screen, string exit) => $"gate:{screen}:{exit}";

    /// <summary>The trigger of the Gate beat that plays as the key opens an exit.</summary>
    public static string UnlockTrigger(string screen, string exit) => $"unlock:{screen}:{exit}";

    /// <summary>Play the Gate beat for <paramref name="trigger"/> over the field. A shut exit with no
    /// Gate beat says nothing.</summary>
    private async Task PlayGateLines(IFieldStage stage, string trigger)
    {
        var beat = Beats.FirstOrDefault(b => b.Kind == BeatKind.Gate && b.Trigger == trigger);
        if (beat?.Sequence == null)
        {
            GD.Print($"[Prologue] {trigger} has no Gate beat.");
            return;
        }
        if (beat.Once && !World.SaidGates.Add(trigger)) return;
        await PlayFieldLines(stage, beat.Sequence, story: trigger.StartsWith("unlock:"), near: true);
    }

    /// <summary>One narration line over the field for what a chest held.</summary>
    private static DialogueSequence FoundLines(ChestLoot loot) => EventLine($"found:{loot.Chest}", loot.FoundText);

    private static DialogueSequence EventLine(string id, string text)
    {
        var sequence = new DialogueSequence { Id = id, Backdrop = DialogueBackdrop.Field };
        sequence.Lines.Add(new DialogueLine { Text = text, IsNarration = true });
        return sequence;
    }

    private async Task PlayFieldBeat(IFieldStage stage, int index, PrologueBeat beat)
    {
        switch (beat.Kind)
        {
            case BeatKind.Dialogue when beat.Picture is { } picture:
                await stage.StandForAsync(beat.Trigger);
                await Fade.FadeIn(BlackoutSeconds);
                Picture.Open(picture);
                await Fade.FadeOut(BlackoutSeconds);
                await TalkOverPicture(beat.Sequence);
                var title = await PlayOverPicture(beat);
                await Fade.FadeIn(BlackoutSeconds);
                title?.QueueFree();
                Picture.Close();
                await Fade.FadeOut(BlackoutSeconds);
                break;
            case BeatKind.Dialogue when beat.Sequence is { } sequence:
                await stage.StandForAsync(beat.Trigger);
                await PlayFieldLines(stage, sequence, story: true, holdFrame: FightFollows(index));
                break;
            case BeatKind.Dialogue:
                break;
            case BeatKind.Encounter:
                await LeadIn(stage, stage.ContactAsync(beat.Trigger), Runner.MusicOf(beat.Encounter));
                string next = !beat.EndsField && Runner.GoesOnInPlace(beat.Encounter) ? SceneAfter(index) : "";
                Runner.StartFrom(stage.FightPlaces(beat.Trigger));
                await stage.SuspendAsync(keep: next.Length > 0);
                await PlayEncounter(beat.Encounter, next);
                stage.StoryFightWon(beat.Trigger, Runner.FightEnd);
                if (beat.EndsField) break;
                await stage.ResumeAsync();
                ShowParty(stage, false);
                ShowWardrobe();
                _partyAfterFight = true;
                break;
            default:
                await PlayBeat(index, beat);
                break;
        }
    }

    /// <summary>Play <paramref name="lines"/> while the open picture's camera moves, then wait for its last framing. With no lines, wait there for the player.</summary>
    public async Task TalkOverPicture(DialogueSequence? lines)
    {
        if (lines != null)
        {
            await Dialogue.Play(lines);
            Picture.Hurry();
        }
        await Picture.Arrive();
        if (lines == null) await Picture.WaitForAdvance();
    }

    /// <summary>Show <paramref name="beat"/>'s card over the open picture. It stays up for the caller to free under the black.</summary>
    public async Task<TitleCard?> PlayOverPicture(PrologueBeat beat)
    {
        if (beat.Card == null) return null;
        var card = beat.Card.Instantiate<TitleCard>();
        AddChild(card);
        await card.Play();
        return card;
    }

    /// <summary>A roamer fight: park the field behind the black, run <paramref name="fight"/> on the
    /// combat scene until it is won (a defeat prepares the same fight again), take the roamer off
    /// the field and build the field again where the party stood.</summary>
    private async Task PlayFieldFight(IFieldStage stage, FieldEncounter fight)
    {
        await LeadIn(stage, stage.ContactAsync(fight), "battle");
        await stage.SuspendAsync();
        if (_prepared != 0) Runner.Release(_prepared);
        _prepared = 0;
        while (true)
        {
            await Runner.PrepareField(fight);
            var outcome = await RevealAndRun(() => Runner.RunField(fight));
            await Fade.FadeIn(BlackoutSeconds);
            Runner.ReleaseField(fight);
            if (outcome == EncounterOutcome.Victory) break;
        }
        stage.Beaten(fight);
        await stage.ResumeAsync();
        ShowParty(stage, false);
        ShowWardrobe();
        _partyAfterFight = true;
    }

    /// <summary>Play <paramref name="sequence"/> in the dialogue box over the live field, with the
    /// camera framed on the party and any story pack that stepped out, or for a story beat still waits. A <paramref name="story"/>
    /// beat shows the letterbox from its first line to its last; chest, gate and shut-exit lines show
    /// none. With <paramref name="holdFrame"/> the framing stays for the fight's lead-in. With <paramref name="near"/>, for lines the player
    /// started, the camera keeps its place. <paramref name="close"/>: lines that follow move it themselves. With <paramref name="goesOn"/> other lines follow at once, and the bars and the view stay.</summary>
    private async Task PlayFieldLines(IFieldStage stage, DialogueSequence sequence, bool story = false, bool holdFrame = false, bool near = false, bool goesOn = false, bool close = false)
    {
        if (!Fade.IsClear) await Fade.FadeOut(BoardRevealSeconds);
        Fade.DropStill(StillFadeSeconds);
        _fieldSequence = sequence;
        stage.TextTop = Dialogue.TopFor(sequence);
        bool soft = story && !near && stage.FrameSoftly();
        if (near) stage.FrameTalk(close || sequence.SetsView);
        else if (!soft) stage.FrameDialogue(waiting: story);
        if (story) Letterbox.ShowBars();
        try
        {
            if (soft) await stage.SettleSoftlyAsync();
            await Dialogue.Play(sequence);
            await PlayFieldEnd(sequence);
            if (_whiteOut is { } white) await white;
            await stage.PlayOutAsync();
        }
        finally
        {
            _whiteOut = null;
            FlushFieldCues();
            FadeFieldSounds();
            _fieldSequence = null;
            if (story && !goesOn) Letterbox.HideBars();
            if (!holdFrame && !goesOn) stage.ReleaseDialogue();
        }
    }

    /// <summary>Seconds in which the last picture of a fight, with its panels, melts into the scene that goes on from it.</summary>
    [Export] public float StillFadeSeconds { get; set; } = 0.35f;

    /// <summary>The score of the scene that follows beat <paramref name="index"/> under the same trigger, or empty.</summary>
    private string SceneAfter(int index)
        => index + 1 < Beats.Count && Beats[index + 1] is { Kind: BeatKind.Dialogue, Sequence: not null, Picture: null } next && next.Trigger == Beats[index].Trigger && !Skips(next)
            ? ScoreOf(next) : "";

    /// <summary>True when the next beat of beat <paramref name="index"/>'s trigger is an encounter.</summary>
    private bool FightFollows(int index)
    {
        string trigger = Beats[index].Trigger;
        for (int i = index + 1; i < Beats.Count && Beats[i].Trigger.Length > 0; i++)
            if (Beats[i].Trigger == trigger && Beats[i].Kind != BeatKind.Gate) return Beats[i].Kind == BeatKind.Encounter;
        return false;
    }
}
