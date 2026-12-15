using System.Collections.Generic;
using System.Linq;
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

    /// <summary>Start <paramref name="line"/>'s cues on the field, then hop its speaker.</summary>
    private void PlayFieldCues(DialogueLine line)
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
        if (!line.IsNarration) cast.Hop(line.Speaker);
    }

    private void PlayFieldCue(StageCue cue, IFieldCast cast, DialogueSequence sequence)
    {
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
