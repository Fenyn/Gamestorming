using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Story;
using Ungilded.Story.Cutscene;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>Talks on the homestead, played over the map the party stands on.</summary>
public partial class HomesteadMode
{
    [Export] public DialogueBox Speech { get; set; } = null!;

    /// <summary>The portraits of those who are no heroes.</summary>
    [Export] public Godot.Collections.Array<SpeakerPortraits> Faces { get; set; } = new();

    private DialogueSequence? _lines;

    /// <summary>Play <paramref name="lines"/> to the end, with the party held and the clock stopped. The field's
    /// <see cref="World.FieldActors.Speakers"/> say who speaks. True once the last line is over, false when the talk could not play.</summary>
    /// <param name="before">Runs before each line, which waits for it.</param>
    /// <param name="after">Runs after the last line, while the camera is still on the talk.</param>
    /// <param name="close">The camera closes in on those who talk.</param>
    public async Task<bool> Talk(DialogueSequence lines, Func<DialogueLine, Task>? before = null, Func<Task>? after = null, bool close = true)
    {
        if (_lines != null) return false;
        _lines = lines;
        var (held, hud) = (Field.Held, Hud.Visible);
        Field.Held = true;
        Hud.Visible = false;
        try
        {
            Speech.Portraits = SpeakerPortraits.OfTalk(lines, Field.Actors.Speakers, Faces);
            Speech.BeforeLine = line => Stage(line, before);
            Field.Camera.TextTop = Speech.TopFor(lines);
            Field.Framing.FrameTalk(close);
            await Speech.Play(lines);
            if (!IsInsideTree()) return false;
            if (lines.EndCues.Count > 0) await Play(lines.EndCues);
            if (after != null && IsInsideTree()) await after();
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
                Field.Framing.ReleaseDialogue();
                Hud.Visible = hud;
                Field.Held = held;
            }
        }
    }

    /// <summary>The player used the key at a hero about their day.</summary>
    private void OnSpot(string screen, string person, StorySpotKind kind, string beat)
    {
        if (beat == FieldTalk.TalkTrigger) _ = TalkWith(person);
    }

    private async Task TalkWith(string hero)
    {
        Field.Held = true;
        try
        {
            await Field.Talk.GatherAsync(FieldTalk.TalkTrigger);
            if (!IsInstanceValid(this) || !IsInsideTree()) return;
            if (Field.Talk.BeginTalk(FieldTalk.TalkTrigger) is { Sequence: { } lines } talk && await Talk(lines, close: talk.FramesClose)) Rounds.TalkedTo(hero);
            // The press that closed the box must not start the next talk.
            if (IsInstanceValid(this) && IsInsideTree()) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        catch (Exception e)
        {
            GD.PushError($"[Homestead] the talk with {hero} failed: {e}");
        }
        finally
        {
            if (IsInstanceValid(this) && IsInsideTree())
            {
                Field.Talk.EndTalk();
                Field.Held = false;
            }
        }
    }

    private async Task Stage(DialogueLine line, Func<DialogueLine, Task>? before)
    {
        if (before != null) await before(line);
        if (!IsInsideTree()) return;
        if (line.StageCues.Count > 0) await Play(line.StageCues);
        if (!line.IsNarration && IsInsideTree()) Field.Actors.Hop(line.Speaker);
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
        float wait = cues.Where(cue => cue.Wait).Select(cue => cue.Delay + cue.SecondsOn(Field.Cast)).DefaultIfEmpty(0f).Max();
        if (wait > 0f) await ToSignal(After(wait), SceneTreeTimer.SignalName.Timeout);
    }

    private SceneTreeTimer After(float seconds) => GetTree().CreateTimer(seconds, processAlways: false);

    private void PlayCue(StageCue cue)
    {
        if (!cue.PlayOnField(Field.Cast)) GD.PushWarning($"[Homestead] {_lines?.Id}: {cue.GetType().Name} does nothing on this map.");
    }
}
