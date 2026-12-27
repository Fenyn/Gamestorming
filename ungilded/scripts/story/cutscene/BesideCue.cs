using System.Collections.Generic;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>A hero of the field walks to another's side, so neither hides the other, and looks out toward the viewer. One who
/// stands there already only turns.</summary>
[GlobalClass]
public partial class BesideCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";
    [Export] public StringName Other { get; set; } = "";

    public override IEnumerable<StringName> People => [Actor];

    public override bool PlayOnField(IFieldCast cast) => cast.StandBeside(Actor, Other);
}
