using Godot;

namespace Ungilded.World;

/// <summary>A thing of a map that is there between two story steps. A <see cref="Story.Cutscene.ThingCue"/> can show or take it
/// in a talk; from the next step on the steps decide again. With the same step in both it is there only by cue.</summary>
public partial class StepThing : Node3D
{
    public static readonly StringName Group = "ward_step_things";

    /// <summary>The name the cues call it by.</summary>
    [Export] public StringName ThingId { get; set; } = "";
    [Export] public string From { get; set; } = "";
    [Export] public string Until { get; set; } = "";

    public override void _Ready() => AddToGroup(Group);

    public void Show(WorldState state) => Visible = state.StepDone(From) && (Until.Length == 0 || !state.StepDone(Until));
}
