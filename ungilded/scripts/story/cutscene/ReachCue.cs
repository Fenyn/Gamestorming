using System.Collections.Generic;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>A hero of the field steps up to another until a pixel of the one's reaching picture meets a pixel of the other's, as the camera sees them.</summary>
[GlobalClass]
public partial class ReachCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";
    [Export] public StringName Other { get; set; } = "";

    /// <summary>The fingertips in <see cref="Actor"/>'s picture, from the top left, unflipped.</summary>
    [Export] public Vector2I Hand { get; set; }

    /// <summary>The place in <see cref="Other"/>'s picture they touch.</summary>
    [Export] public Vector2I At { get; set; }

    public override IEnumerable<StringName> People => [Actor];

    /// <summary>What is left of the walk.</summary>
    public override float SecondsOn(IFieldCast cast) => cast.WalkSeconds(Actor);

    public override bool PlayOnField(IFieldCast cast) => cast.StepWithinReach(Actor, Other, Hand, At);
}
