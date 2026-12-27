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
        FadeFieldSounds();
        FlushFieldCues();
        if (LiveField?.Cast is not { } cast)
        {
            if (line.StageCues.Count > 0) LogSkippedCues(sequence);
            return;
        }
        PlayAll(line.StageCues, cast, sequence);
        await WaitForCues(line.StageCues, cast);
        if (!line.IsNarration) cast.Hop(line.Speaker);
    }

    private void PlayAll(IEnumerable<StageCue> cues, IFieldCast cast, DialogueSequence sequence)
    {
        foreach (var cue in cues)
        {
            if (cue.Delay > 0f) PlayFieldCueLater(cue, sequence);
            else PlayFieldCue(cue, cast, sequence);
        }
    }

    private async Task WaitForCues(IEnumerable<StageCue> cues, IFieldCast cast)
    {
        float wait = cues.Where(c => c.Wait && c.SecondsOn(cast) > 0f).Select(c => c.Delay + c.SecondsOn(cast)).DefaultIfEmpty(0f).Max();
        if (wait > 0f) await Pause(wait);
        if (cues.OfType<StillCue>().FirstOrDefault() is not { } still) return;
        bool pressed = false;
        ulong began = Time.GetTicksMsec();
        void Press() => pressed |= still.CutTo.Length == 0 || Time.GetTicksMsec() - began >= still.CutAfter * 1000f;
        Dialogue.PressedEarly += Press;
        if (still.ViewDistance > 0f) LiveField?.FrameQuiet(still.ViewDistance);
        try { await WaitUntilStill(still, cast, () => pressed); }
        finally
        {
            Dialogue.PressedEarly -= Press;
            if (still.ViewDistance > 0f && LiveField?.Cast == cast) LiveField.FrameQuiet(0f);
        }
        if (still.Then.Length == 0 || LiveField?.Cast != cast || _fieldSequence is not { } sequence) return;
        PlayAll(still.Then, cast, sequence);
        await WaitForCues(still.Then, cast);
    }

    private async Task WaitUntilStill(StillCue still, IFieldCast cast, System.Func<bool> pressed)
    {
        bool hurried = false;
        for (double waited = 0; waited < still.AtMost && IsInstanceValid(this) && LiveField?.Cast == cast && (!cast.Settled || _fieldDelayed.Count > 0); waited += GetProcessDeltaTime())
        {
            if (still.CutTo.Length > 0 && pressed())
            {
                await CutToEnd(still, cast);
                return;
            }
            if (!hurried && pressed())
            {
                hurried = true;
                foreach (var cue in still.Hurry) cue.PlayOnField(cast);
            }
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
    }

    private async Task CutToEnd(StillCue still, IFieldCast cast)
    {
        await Fade.FadeIn(still.CutSeconds);
        if (!IsInstanceValid(this) || LiveField?.Cast != cast) return;
        _fieldDelayed.Clear();
        cast.DropActs();
        foreach (var cue in still.CutTo) cue.PlayOnField(cast);
        await Pause(still.DarkSeconds);
        await Fade.FadeOut(still.CutSeconds);
    }

    /// <summary>Play the cues <paramref name="sequence"/> has after its last line, with the dialogue box closed.</summary>
    private async Task PlayFieldEnd(DialogueSequence sequence)
    {
        if (sequence.EndCues.Count == 0) return;
        if (LiveField?.Cast is not { } cast)
        {
            GD.PushWarning($"[Prologue] {sequence.Id}: no field to play its {sequence.EndCues.Count} end cues on.");
            return;
        }
        FlushFieldCues();
        PlayAll(sequence.EndCues, cast, sequence);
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
        if (cue is BlackCutCue blow)
        {
            _whiteOut = StrikeOnField(blow, cast);
            return;
        }
        if (cue is CloseViewCue close)
        {
            LiveField?.FrameClose(close.Metres, close.Seconds);
            return;
        }
        if (cue is SoundCue sound)
        {
            var player = sound.PlayUnder(this);
            if (sound.FadeSeconds > 0f) _fading.Add((player, sound.FadeSeconds));
            return;
        }
        if (!cue.PlayOnField(cast)) LogSkippedCues(sequence);
    }

    /// <summary>Black in one frame with the effect on it, where the blow landed. The black is the director's own once the effect is over.</summary>
    private async Task StrikeOnField(BlackCutCue blow, IFieldCast cast)
    {
        if (blow.Cut?.Instantiate() is not BlackCut cut) return;
        cut.BlackSeconds = blow.Holds;
        if (cut.Mark is { } mark && cast.OnScreen(blow.Actor, blow.Pixel) is { } at) mark.Position = at;
        AddChild(cut);
        await cut.Strike();
        if (!IsInstanceValid(this)) return;
        Fade.Tint(Colors.Black);
        Fade.SetOpaque(true);
        cut.QueueFree();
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

    /// <summary>Sounds that end with their line.</summary>
    private readonly List<(AudioStreamPlayer Player, float Seconds)> _fading = new();

    private void FadeFieldSounds()
    {
        foreach (var (player, seconds) in _fading.Where(sound => IsInstanceValid(sound.Player)))
        {
            var tween = player.CreateTween();
            tween.TweenProperty(player, "volume_linear", 0f, seconds);
            tween.TweenCallback(Callable.From(player.QueueFree));
        }
        _fading.Clear();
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
