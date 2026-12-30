using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Story;
using Ungilded.Story.Cutscene;

namespace Ungilded.Homestead;

/// <summary>Talks on the homestead, played over the map the party stands on.</summary>
public partial class HomesteadMode
{
    [Export] public DialogueBox Speech { get; set; } = null!;

    /// <summary>The sprite folder whose face a speaker shows who is no hero.</summary>
    [Export] public Godot.Collections.Dictionary<string, string> Faces { get; set; } = new();

    private DialogueSequence? _lines;

    /// <summary>Play <paramref name="lines"/> to the end, with the party held and the clock stopped. The field's
    /// <see cref="World.FieldSegment.Speakers"/> say who speaks. True once the last line is over, false when the talk could not play.</summary>
    public async Task<bool> Talk(DialogueSequence lines)
    {
        if (_lines != null) return false;
        _lines = lines;
        var (held, hud) = (Field.Held, Hud.Visible);
        Field.Held = true;
        Hud.Visible = false;
        try
        {
            Speech.Portraits = SpeakerPortraits.OfTalk(lines, Field.Speakers, Faces);
            Speech.BeforeLine = Stage;
            Field.Camera.TextTop = Speech.TopFor(lines);
            Field.FrameTalk(close: true);
            await Speech.Play(lines);
            if (!IsInsideTree()) return false;
            if (lines.EndCues.Count > 0) await Play(lines.EndCues);
            return IsInsideTree();
        }
        catch (Exception e)
        {
            GD.PushError($"[Homestead] the talk {lines.Id} failed: {e}");
            return false;
        }
        finally
        {
            _lines = null;
            if (IsInstanceValid(this) && IsInsideTree())
            {
                Speech.BeforeLine = null;
                Field.ReleaseDialogue();
                Hud.Visible = hud;
                Field.Held = held;
            }
        }
    }

    private async Task Stage(DialogueLine line)
    {
        if (line.StageCues.Count > 0) await Play(line.StageCues);
        if (!line.IsNarration && IsInsideTree()) Field.Hop(line.Speaker);
    }

    /// <summary>Start the cues on the people of the map, and wait for those marked <see cref="StageCue.Wait"/>.</summary>
    private async Task Play(Godot.Collections.Array<StageCue> cues)
    {
        var lines = _lines;
        foreach (var cue in cues)
        {
            if (cue.Delay <= 0f) PlayCue(cue);
            else After(cue.Delay).Timeout += () => { if (IsInstanceValid(this) && lines == _lines) PlayCue(cue); };
        }
        float wait = cues.Where(cue => cue.Wait).Select(cue => cue.Delay + cue.SecondsOn(Field)).DefaultIfEmpty(0f).Max();
        if (wait > 0f) await ToSignal(After(wait), SceneTreeTimer.SignalName.Timeout);
    }

    private SceneTreeTimer After(float seconds) => GetTree().CreateTimer(seconds, processAlways: false);

    private void PlayCue(StageCue cue)
    {
        if (!cue.PlayOnField(Field)) GD.PushWarning($"[Homestead] {_lines?.Id}: {cue.GetType().Name} does nothing on this map.");
    }
}
