using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Story.Cutscene;

namespace Ungilded.Story;

/// <summary>
/// A line's stage cues on the walkable field. The cues that turn an actor toward another, pop an
/// emote or hop the speaker play on the field's actors (<see cref="IFieldStage.Cast"/>): the walker,
/// the follower and the story pack. Walks, shots and the other set cues are skipped there, with one
/// log line per sequence. A delayed cue plays after its delay or when the next line starts, whichever
/// comes first, as on a set.
/// </summary>
public partial class PrologueDirector
{
    private readonly List<StageCue> _fieldDelayed = new();

    /// <summary>Start <paramref name="line"/>'s cues on the field, then hop its speaker once the cues marked
    /// <see cref="StageCue.Wait"/> are over. The line waits for the same.</summary>
    private async Task PlayFieldCues(DialogueLine line)
    {
        if (_fieldSequence is not { } sequence) return;
        FlushFieldCues();
        if (LiveField?.Cast is not { } cast)
        {
            if (line.StageCues.Count > 0) LogSkippedCues(sequence);
            return;
        }
        foreach (var cue in line.StageCues)
        {
            if (cue.Delay > 0f) PlayFieldCueLater(cue, sequence);
            else PlayFieldCue(cue, cast, sequence);
        }
        await WaitForCues(line.StageCues, cast);
        if (!line.IsNarration) cast.Hop(line.Speaker);
    }

    private async Task WaitForCues(IEnumerable<StageCue> cues, IFieldCast cast)
    {
        float wait = cues.Where(c => c.Wait && c.SecondsOn(cast) > 0f).Select(c => c.Delay + c.SecondsOn(cast)).DefaultIfEmpty(0f).Max();
        if (wait > 0f) await Pause(wait);
        if (cues.OfType<StillCue>().FirstOrDefault() is not { } still) return;
        for (double waited = 0; waited < still.AtMost && IsInstanceValid(this) && LiveField?.Cast == cast && (!cast.Settled || _fieldDelayed.Count > 0); waited += GetProcessDeltaTime())
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    /// <summary>Play the cues <paramref name="sequence"/> has after its last line, with the dialogue box closed.</summary>
    private async Task PlayFieldEnd(DialogueSequence sequence)
    {
        if (sequence.EndCues.Count == 0 || LiveField?.Cast is not { } cast) return;
        FlushFieldCues();
        foreach (var cue in sequence.EndCues)
        {
            if (cue.Delay > 0f) PlayFieldCueLater(cue, sequence);
            else PlayFieldCue(cue, cast, sequence);
        }
        await WaitForCues(sequence.EndCues, cast);
    }

    /// <summary>The colour a cue is bringing up over the screen, or null.</summary>
    private Task? _whiteOut;

    private void PlayFieldCue(StageCue cue, IFieldCast cast, DialogueSequence sequence)
    {
        if (cue is WhiteOutCue white)
        {
            Fade.Tint(white.Color);
            _whiteOut = Fade.FadeIn(white.Seconds);
            return;
        }
        if (cue is SoundCue sound)
        {
            sound.PlayUnder(this);
            return;
        }
        if (!cue.PlayOnField(cast)) LogSkippedCues(sequence);
    }

    private void PlayFieldCueLater(StageCue cue, DialogueSequence sequence)
    {
        _fieldDelayed.Add(cue);
        GetTree().CreateTimer(cue.Delay).Timeout += () =>
        {
            if (!IsInstanceValid(this) || !_fieldDelayed.Remove(cue) || _fieldSequence != sequence) return;
            if (LiveField?.Cast is { } cast) PlayFieldCue(cue, cast, sequence);
        };
    }

    /// <summary>Play every delayed cue still waiting, at once.</summary>
    private void FlushFieldCues()
    {
        var pending = _fieldDelayed.ToList();
        _fieldDelayed.Clear();
        if (_fieldSequence is not { } sequence || LiveField?.Cast is not { } cast) return;
        foreach (var cue in pending) PlayFieldCue(cue, cast, sequence);
    }

    private void LogSkippedCues(DialogueSequence sequence)
    {
        if (sequence == _cuesLogged) return;
        _cuesLogged = sequence;
        GD.Print($"[Prologue] {sequence.Id}: walk, shot and set cues skipped on the field.");
    }
}
