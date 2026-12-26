using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Ungilded.Content;
using Ungilded.Story.Cutscene;

namespace Ungilded.Story;

/// <summary>The live field of a <see cref="BeatKind.Field"/> beat, as the director drives it.</summary>
public interface IFieldStage
{
    /// <summary>Fires with the beat id of each story spot the party sets off.</summary>
    event Action<string>? Triggered;

    /// <summary>Fires when the party uses a way out of the field.</summary>
    event Action? Left;

    /// <summary>Fires when the player uses a way out that is still shut.</summary>
    event Action? LeaveRefused;

    /// <summary>Fires when the party touches a roamer, with the fight it rolled.</summary>
    event Action<FieldEncounter>? Fought;

    /// <summary>Fires with the screen id and exit id of a gated exit the player tried while its
    /// gate spot has not played.</summary>
    event Action<string, string>? GateRefused;

    /// <summary>Fires with the screen id and exit id of a gate as the party's key opens it. It opens once the
    /// director gives the party back.</summary>
    event Action<string, string>? GateUnlocked;

    /// <summary>The roamer whose fight <paramref name="encounter"/> was won is gone for the run.
    /// The director calls it before <see cref="ResumeAsync"/>.</summary>
    void Beaten(FieldEncounter encounter);

    /// <summary>True when a shut way out has lines to play, so it shows the key cue.</summary>
    bool ShutExitsSpeak { set; }

    /// <summary>Open the field on the spot of <paramref name="start"/>, whose beats play next. That spot
    /// and every spot whose beat id is in <paramref name="played"/> count as played, so they do not fire
    /// and show no cue. The pack of <paramref name="start"/> still stands when its fight is
    /// <paramref name="fightAhead"/>. A start past the field's first beat calls it as the field opens.</summary>
    void StartAt(string start, IReadOnlyCollection<string> played, bool fightAhead);

    /// <summary>Let a way out of the field work. The director calls it once the field-ending beat
    /// has played.</summary>
    void OpenLeave();

    /// <summary>Stop the party. Input is ignored until <see cref="HandBack"/>.</summary>
    void Hold();

    /// <summary>Give the party back to the player.</summary>
    void HandBack();

    /// <summary>Frame the party for a dialogue: the camera holds its yaw, closes in and lifts the
    /// party above the dialogue box, and takes no orbit or zoom input. With <paramref name="waiting"/>,
    /// a story pack still waiting in the room is framed too.</summary>
    void FrameDialogue(bool waiting = false);

    /// <summary>Give the camera back to the player after a dialogue or a contact.</summary>
    void ReleaseDialogue();

    /// <summary>The story pack of the spots whose beat is <paramref name="trigger"/> turns to the
    /// party, shows its emote and steps toward it. Completes when it stands again; at once when the
    /// trigger has no pack.</summary>
    Task StepOutAsync(string trigger);

    /// <summary>The heroes walk to where the map wants them for the beats of <paramref name="trigger"/> and turn as it says.
    /// Completes when they stand; at once when the map says nothing.</summary>
    Task StandForAsync(string trigger) => Task.CompletedTask;

    /// <summary>What the map still plays after the last line of a beat, up to the fade.</summary>
    Task PlayOutAsync() => Task.CompletedTask;

    /// <summary>The contact before a roamer fight: the creatures hold still, the camera pushes toward
    /// where the leader and the roamer meet and the screen flashes. Completes when the push ends; the
    /// camera holds until <see cref="ReleaseDialogue"/>.</summary>
    Task ContactAsync(FieldEncounter fight);

    /// <summary>The contact before the story fight of <paramref name="trigger"/>, toward its pack.</summary>
    Task ContactAsync(string trigger);

    /// <summary>The story spots of <paramref name="triggers"/> do nothing in this run.</summary>
    void CloseSpots(IReadOnlyCollection<string> triggers) { }

    /// <summary>The story fight of <paramref name="trigger"/> was won: its pack is gone for the run. <paramref name="end"/>: where it left everyone, if the story goes on from there.
    /// The director calls it before <see cref="ResumeAsync"/>.</summary>
    void StoryFightWon(string trigger, Ungilded.Content.WaveFightEnd? end);

    /// <summary>The field actors a dialogue line's stage cues play on, or null when there are none.</summary>
    IFieldCast? Cast { get; }

    /// <summary>Take the field down for a fight and keep where the party stands.</summary>
    Task SuspendAsync();

    /// <summary>Build the field again after a fight, with the party where it stood.</summary>
    Task ResumeAsync();

    /// <summary>The heroes' hit points for the field's party rows; with <paramref name="show"/> the
    /// rows show for a moment. A field without rows ignores it.</summary>
    void ShowParty(IReadOnlyList<HeroHealth> heroes, bool show) { }

    /// <summary>The second hero is with the party.</summary>
    bool Together => true;

    /// <summary>Wait for the one that the talk of <paramref name="trigger"/> is with, while they are on their way.</summary>
    Task GatherAsync(string trigger) => Task.CompletedTask;

    /// <summary>The talk that <paramref name="trigger"/> stands for, with the two turned to each other, or null for any other trigger.</summary>
    Ungilded.World.TalkEntry? BeginTalk(string trigger) => null;

    /// <summary>The talk is over, with the beats it set off.</summary>
    void EndTalk() { }

    /// <summary>Walk the party back once the lines of a talk that turns them back are over. Nothing for any other talk.</summary>
    Task TurnBackAsync() => Task.CompletedTask;

    /// <summary>Count a story step as done. An empty one does nothing.</summary>
    void MarkStep(string step) { }

    /// <summary>Free the field.</summary>
    void Close();
}
