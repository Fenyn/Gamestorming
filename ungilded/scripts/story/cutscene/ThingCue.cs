using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Shows or takes a thing of the map, as when someone puts it down or picks it up. A set has its own props, so nothing plays there.</summary>
[GlobalClass]
public partial class ThingCue : StageCue
{
    [Export] public StringName Thing { get; set; } = "";
    [Export] public bool Shows { get; set; } = true;

    public override bool PlayOnField(IFieldCast cast) => cast.ShowThing(Thing, Shows);
}
