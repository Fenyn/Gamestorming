using Godot;

namespace Ungilded.Story;

public enum BeatKind
{
    /// <summary>Full-screen narration pages over black.</summary>
    Narration,
    /// <summary>Dialogue box over the sequence's <see cref="DialogueSequence.Backdrop"/>.</summary>
    Dialogue,
    /// <summary>One encounter through the <see cref="IEncounterRunner"/>.</summary>
    Encounter,
    /// <summary>The walkable field. The beats after it that have a <see cref="PrologueBeat.Trigger"/>
    /// play when the party sets off their story spot.</summary>
    Field,
    /// <summary>The lines a shut exit answers with when the player tries it (<see cref="PrologueBeat.Trigger"/>
    /// "gate:screen:exit"), or the lines as its key opens it ("unlock:screen:exit"). Never played in order.</summary>
    Gate,
}

/// <summary>One step of the Prologue, run in order by <see cref="PrologueDirector"/>.</summary>
[GlobalClass]
public partial class PrologueBeat : Resource
{
    [Export] public BeatKind Kind { get; set; }

    /// <summary>The lines for a Narration or Dialogue beat. A triggered beat with none only marks its spot as
    /// played for a run that starts past it.</summary>
    [Export] public DialogueSequence? Sequence { get; set; }

    /// <summary>Only the Tutorial plays this beat. Story mode skips it, and its story spot does nothing there.</summary>
    [Export] public bool TutorialOnly { get; set; }

    /// <summary>The encounter for an Encounter beat.</summary>
    [Export(PropertyHint.Range, "1,4,1")] public int Encounter { get; set; } = 1;

    /// <summary>The story spot beat id that plays this beat on the field. A beat with a trigger
    /// belongs to the Field beat before it, and its dialogue plays over the field.</summary>
    [Export] public string Trigger { get; set; } = "";

    /// <summary>Gate beat: the lines play on the first try only.</summary>
    [Export] public bool Once { get; set; }

    /// <summary>The field closes after this beat and the director goes on down the list.</summary>
    [Export] public bool EndsField { get; set; }

    /// <summary>Where the field puts the party when the run starts at this beat: the screen id.
    /// Set on a Field beat, and on the first beat of a trigger's run so a jump to it lands near
    /// its spot. Empty keeps the field scene's own start.</summary>
    [Export] public string StartScreen { get; set; } = "";

    /// <summary>The exit of <see cref="StartScreen"/> the party stands one tile in from.</summary>
    [Export] public string StartExit { get; set; } = "";

    /// <summary>Field beat: the lines that play when the player uses a way out of the field before
    /// the field-ending beat. Empty leaves a shut way out silent and without a key cue.</summary>
    [Export] public DialogueSequence? ShutSequence { get; set; }

    /// <summary>What the beat's lines play over: the field for a triggered beat, else the
    /// sequence's own backdrop.</summary>
    public DialogueBackdrop Backdrop => Trigger.Length > 0
        ? DialogueBackdrop.Field
        : Sequence?.Backdrop ?? DialogueBackdrop.Black;

    /// <summary>Short label for logs and checks: "narration:id", "dialogue:id:board",
    /// "dialogue:id:field", "encounter:2", "field:screen".</summary>
    public string Describe() => Kind switch
    {
        BeatKind.Narration => $"narration:{Sequence?.Id}",
        BeatKind.Dialogue => $"dialogue:{Sequence?.Id}:{Backdrop.ToString().ToLowerInvariant()}",
        BeatKind.Field => $"field:{StartScreen}",
        BeatKind.Gate => $"gate:{Sequence?.Id}",
        _ => $"encounter:{Encounter}",
    };
}
