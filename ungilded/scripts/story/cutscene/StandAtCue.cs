using System.Collections.Generic;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Puts someone of the field at a place of the map at once. Only for behind the black.</summary>
[GlobalClass]
public partial class StandAtCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";
    [Export] public StringName Mark { get; set; } = "";

    public override IEnumerable<StringName> People => [Actor];

    public override bool PlayOnField(IFieldCast cast) => cast.StandAt(Actor, Mark);
}
