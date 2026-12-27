using System;
using Godot;

namespace Ungilded.World;

/// <summary>When an exit of this map is open. Put it anywhere in the map's landmark scene. An exit with none is always open;
/// one with several is open during any of them.</summary>
public partial class DoorHours : Node
{
    public static readonly StringName Group = "ward_door_hours";

    /// <summary>The exit's letter on this map.</summary>
    [Export] public string Exit { get; set; } = "";

    /// <summary>The step the door opens at. Empty: open from the start.</summary>
    [Export] public string OpensAfter { get; set; } = "";

    /// <summary>The step it shuts at again. Empty: never.</summary>
    [Export] public string ShutsAfter { get; set; } = "";

    /// <summary>The lines when the player tries the shut door. None shows the field's "Locked".</summary>
    [Export] public TalkEntry[] ShutTalks { get; set; } = Array.Empty<TalkEntry>();

    /// <summary>The <see cref="WardPerson.PersonId"/> whose talk starts when the player tries the shut door, before any of
    /// <see cref="ShutTalks"/>.</summary>
    [Export] public StringName Calls { get; set; } = "";

    public override void _Ready() => AddToGroup(Group);

    public bool IsOpen(WorldState state) => state.StepDone(OpensAfter) && (ShutsAfter.Length == 0 || !state.StepDone(ShutsAfter));
}
