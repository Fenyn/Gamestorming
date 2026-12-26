using System;
using Godot;

namespace Ungilded.World;

/// <summary>Things of a map that a story step changes: <see cref="Before"/> shows until it is done, <see cref="After"/> from then on.</summary>
public partial class StepSwap : Node3D
{
    public static readonly StringName Group = "ward_swaps";

    [Export] public string Step { get; set; } = "";
    [Export] public Node3D[] Before { get; set; } = Array.Empty<Node3D>();
    [Export] public Node3D[] After { get; set; } = Array.Empty<Node3D>();

    /// <summary>The sound as it changes in sight.</summary>
    [Export] public string Sound { get; set; } = "";

    private bool? _done;

    public override void _Ready() => AddToGroup(Group);

    public void Show(WorldState state)
    {
        bool done = state.StepDone(Step);
        if (_done == done) return;
        if (_done != null && Sound.Length > 0) Audio.SoundBoard.Instance?.Play(Sound);
        _done = done;
        foreach (var thing in Before) thing.Visible = !done;
        foreach (var thing in After) thing.Visible = done;
    }
}
