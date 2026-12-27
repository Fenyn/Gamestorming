using System.Linq;
using Godot;
using Godot.Collections;

namespace Ungilded.Story;

/// <summary>What sits behind a dialogue sequence: the black overlay, the encounter board, a
/// cutscene set, or the live field with the party standing in it.</summary>
public enum DialogueBackdrop
{
    Black,
    Board,
    Set,
    /// <summary>The live field of the running Field beat. No set is built and no board prepared;
    /// the speakers' bodies are the party sprites already standing there.</summary>
    Field,
}

/// <summary>An ordered run of lines played in one dialogue box or narration screen.</summary>
[GlobalClass]
public partial class DialogueSequence : Resource
{
    /// <summary>Stable id, taken from the Unity asset name in snake case.</summary>
    [Export] public string Id { get; set; } = "";

    [Export] public Array<DialogueLine> Lines { get; set; } = new();

    [Export] public DialogueBackdrop Backdrop { get; set; } = DialogueBackdrop.Black;

    /// <summary>The <see cref="Cutscene.CutsceneSet"/> scene a <see cref="DialogueBackdrop.Set"/>
    /// backdrop plays on. Consecutive beats with the same scene share one instance.</summary>
    [Export] public PackedScene? CutsceneSet { get; set; }

    /// <summary>Puts the lines in the small cinema box at a place on the screen. Empty keeps the normal box.</summary>
    [Export] public TextPlacement? TextPlace { get; set; }

    /// <summary>Staging on the cutscene set or the field after the last line, with the dialogue box closed.</summary>
    [Export] public Array<Cutscene.StageCue> EndCues { get; set; } = new();

    /// <summary>Seconds the set takes to go to black after the last cue. Zero uses the director's own.</summary>
    [Export] public float EndFadeSeconds { get; set; }

    /// <summary>Some of its cues swing the camera on the field.</summary>
    public bool SetsView => Lines.SelectMany(line => line.StageCues).Concat(EndCues).Any(cue => cue.SetsView);
}
