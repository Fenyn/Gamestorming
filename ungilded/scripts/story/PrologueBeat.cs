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
    /// <summary>A card on black, <see cref="PrologueBeat.Card"/>.</summary>
    Card,
}

/// <summary>The start of the Prologue a beat belongs to (<see cref="PrologueDirector.StartsInLowerWard"/>).</summary>
public enum PrologueOpening
{
    Either,
    LowerWard,
    Sewer,
}

/// <summary>One step of the Prologue, run in order by <see cref="PrologueDirector"/>.</summary>
[GlobalClass]
public partial class PrologueBeat : Resource
{
    [Export] public BeatKind Kind { get; set; }

    /// <summary>The lines for a Narration or Dialogue beat. A triggered beat with none only marks its spot as
    /// played for a run that starts past it.</summary>
    [Export] public DialogueSequence? Sequence { get; set; }

    /// <summary>A triggered Dialogue beat: the painting (a <see cref="CrawlScenery"/>) its lines play over. With no lines it shows until the player advances.</summary>
    [Export] public PackedScene? Picture { get; set; }

    /// <summary>A Card beat's <see cref="TitleCard"/>. On a beat with a <see cref="Picture"/>, the card that shows over it after the lines.</summary>
    [Export] public PackedScene? Card { get; set; }

    /// <summary>Playing this beat to its end opens Freeplay.</summary>
    [Export] public bool UnlocksFreeplay { get; set; }

    /// <summary>Only the Tutorial plays this beat. Story mode skips it, and its story spot does nothing there.</summary>
    [Export] public bool TutorialOnly { get; set; }

    /// <summary>The beat plays only in a run with this start. A Field beat takes its triggered beats with it.</summary>
    [Export] public PrologueOpening Opening { get; set; }

    /// <summary>The encounter for an Encounter beat.</summary>
    [Export(PropertyHint.Range, "1,5,1")] public int Encounter { get; set; } = 1;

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

    /// <summary>Field beat: the field it opens. Empty opens the director's own.</summary>
    [Export] public PackedScene? FieldScene { get; set; }

    /// <summary>Field beat: the party is out beyond the city walls. The Tutorial ends before it.</summary>
    [Export] public bool OutsideWalls { get; set; }

    /// <summary>Field beat: a run that starts here counts story steps from none (<see cref="Ungilded.World.WorldState.Steps"/>).</summary>
    [Export] public bool CountsSteps { get; set; }

    /// <summary>Field beat: the party menu offers a save anywhere on it.</summary>
    [Export] public bool FreeSaves { get; set; }

    /// <summary>Field beat: the party lies unconscious as the field opens, and wakes. A save made there skips it.</summary>
    [Export] public bool PartyAsleep { get; set; }

    /// <summary>Field beat: the lines the party wakes with. Empty wakes them without any.</summary>
    [Export] public DialogueSequence? WakeSequence { get; set; }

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
        BeatKind.Card => "title card",
        _ => $"encounter:{Encounter}",
    };
}
