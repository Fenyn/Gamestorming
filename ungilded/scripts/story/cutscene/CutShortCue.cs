using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>An actor of the field ends a clip early, on a picture from which <see cref="Next"/> can go on without a jump. It holds for the
/// clips the actor still plays from an earlier line (<see cref="RunCue"/>); what follows them comes after.</summary>
[GlobalClass]
public partial class CutShortCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";

    /// <summary>The clip that may end early.</summary>
    [Export] public StringName Clip { get; set; } = "";

    /// <summary>The pictures it may end on, counted from 0.</summary>
    [Export] public int[] Pictures { get; set; } = [];

    /// <summary>The clips in place of all that were still to come.</summary>
    [Export] public StringName[] Next { get; set; } = [];

    public override bool PlayOnField(IFieldCast cast) => cast.CutShort(Actor, Clip, Pictures, Next);
}
