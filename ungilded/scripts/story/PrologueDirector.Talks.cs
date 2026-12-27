using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Ungilded.World;

namespace Ungilded.Story;

/// <summary>Talks with the people of a map, and the story steps they mark.</summary>
public partial class PrologueDirector
{
    /// <summary>The story steps behind a run that starts inside the lower ward, and where the party stands then. Null for any other
    /// start. Set them before <see cref="RunAsync"/>.</summary>
    public IReadOnlyCollection<string>? StartSteps { get; set; }
    public PlaceSave? StartPlace { get; set; }

    /// <summary>The run began in the lower ward.</summary>
    private bool _fromWard;

    /// <summary>True for a beat of the start this run does not have.</summary>
    private bool OtherOpening(PrologueBeat beat) =>
        beat.Opening != PrologueOpening.Either && beat.Opening != (_fromWard ? PrologueOpening.LowerWard : PrologueOpening.Sewer);

    /// <summary>Play the lines of <paramref name="talk"/>, then the beats its step triggers, with the speaker still turned to the
    /// party. True when one of those ends the field.</summary>
    private async Task<bool> PlayTalk(IFieldStage stage, TalkEntry talk, int field, int end, HashSet<int> played)
    {
        try
        {
            while (true)
            {
                stage.MarkStep(talk.MarksFirst);
                if (talk.LeadSeconds > 0f) await Pause(talk.LeadSeconds);
                if (talk.Sequence is { } lines) await PlayFieldLines(stage, lines, story: talk.Bars, near: true, goesOn: talk.Then != null, close: talk.FramesClose);
                if (talk.Then is not { } next) break;
                stage.MarkStep(talk.Marks);
                talk = next;
            }
            await stage.TurnBackAsync();
            // A loaded run knows its steps but not which beats have played.
            bool known = World.StepCounted(talk.Marks);
            stage.MarkStep(talk.Marks);
            bool beats = !known && talk.Marks.Length > 0 && Enumerable.Range(field + 1, end - field - 1).Any(i => Beats[i].Trigger == talk.Marks && !played.Contains(i));
            // The last cue of a talk can leave the screen black. A beat that follows clears it itself.
            if (!beats && !Fade.IsClear) await Fade.FadeOut(BoardRevealSeconds);
            return beats && await PlayTrigger(stage, talk.Marks, field, end, played);
        }
        finally
        {
            stage.EndTalk();
        }
    }

    /// <summary>A new run whose first field counts story steps starts with none done, or with those of the beats before
    /// <paramref name="from"/>. A run that starts past that field counts none, so all are done.</summary>
    private void CountSteps(int from)
    {
        int field = FieldOwning(from);
        for (int i = from; field < 0 && i < Beats.Count; i++)
            if (Beats[i].Kind == BeatKind.Field && !Skips(Beats[i])) field = i;
        if (field < 0 || !Beats[field].CountsSteps) return;
        World.CountSteps(Enumerable.Range(field + 1, Math.Max(0, from - field - 1)).Select(i => Beats[i].Trigger));
    }
}
