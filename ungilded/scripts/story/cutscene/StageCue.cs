using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>
/// One piece of staging on a <see cref="CutsceneSet"/>, carried by a <see cref="DialogueLine"/> and
/// played as the line starts. Positions are board tiles of the set's Prologue board; tiles outside
/// the board stand in its halo. The subclasses are the cue kinds.
/// </summary>
[GlobalClass]
public partial class StageCue : Resource
{
    /// <summary>The line's text waits, with the dialogue box closed, until this cue ends.</summary>
    [Export] public bool Wait { get; set; }

    /// <summary>Seconds after the line starts before the cue plays.</summary>
    [Export] public float Delay { get; set; }

    /// <summary>Seconds the cue takes on the walkable field, for <see cref="Wait"/>. Zero is over at once.</summary>
    public virtual float FieldSeconds => 0f;

    /// <summary>The same for a cue whose length the field knows.</summary>
    public virtual float SecondsOn(IFieldCast cast) => FieldSeconds;

    /// <summary>True for a moment that is over by the next line: a line skipped before the cue starts leaves it out.</summary>
    public virtual bool Passing => false;

    /// <summary>True for a cue that swings the camera on the field. A talk with one closes in from its first line.</summary>
    public virtual bool SetsView => false;

    /// <summary>The actors the cue moves or poses. They finish what an earlier line left them before it plays.</summary>
    public virtual IEnumerable<StringName> People => [];

    /// <summary>Start the cue on <paramref name="set"/>. The task ends when the cue does.</summary>
    public virtual Task Play(CutsceneSet set) => Task.CompletedTask;

    /// <summary>Play the cue on the walkable field's actors. False for a cue the field does not
    /// stage (walks, shots, props), which is skipped there.</summary>
    public virtual bool PlayOnField(IFieldCast cast) => false;
}
