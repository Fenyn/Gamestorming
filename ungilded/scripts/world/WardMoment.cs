using System;
using Godot;

namespace Ungilded.World;

/// <summary>A quiet scripted moment between two steps: people take their <see cref="Poses"/> and hold them while the player walks
/// free. The exits of the map are shut until it ends. It is read from the steps, so a save made in it starts it again.</summary>
public partial class WardMoment : Node3D
{
    public static readonly StringName Group = "ward_moments";

    [Export] public string From { get; set; } = "";
    [Export] public string Until { get; set; } = "";
    [Export] public PoseMark[] Poses { get; set; } = Array.Empty<PoseMark>();

    /// <summary>The party menu offers no save while it runs.</summary>
    [Export] public bool BlocksSaves { get; set; } = true;

    /// <summary>The lines when the player tries to leave.</summary>
    [Export] public TalkEntry[] ExitTalks { get; set; } = Array.Empty<TalkEntry>();

    public override void _Ready() => AddToGroup(Group);

    public bool IsOn(WorldState state) => state.StepCounted(From) && !state.StepDone(Until);
}
