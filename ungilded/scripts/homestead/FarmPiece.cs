using System;
using Godot;

namespace Ungilded.Homestead;

/// <summary>Something put on the farm that changes with what stands beside it or with a turn of the key: a fence, a gate.</summary>
public partial class FarmPiece : BuildingStage
{
    /// <summary>The rails to the north, east, south and west.</summary>
    [Export] public Node3D[] Sides { get; set; } = Array.Empty<Node3D>();

    /// <summary>What is there while a gate is shut, and while it is open.</summary>
    [Export] public Node3D[] WhenShut { get; set; } = Array.Empty<Node3D>();
    [Export] public Node3D[] WhenOpen { get; set; } = Array.Empty<Node3D>();

    public bool Open
    {
        set
        {
            foreach (var part in WhenShut) Stand(part, !value);
            foreach (var part in WhenOpen) Stand(part, value);
        }
    }

    /// <summary>Show one side, 0 to 3 for north, east, south and west.</summary>
    public void Join(int side, bool joined)
    {
        if (side < Sides.Length) Stand(Sides[side], joined);
    }

    /// <summary>A node that does not process takes its bodies out of the way too.</summary>
    private static void Stand(Node3D part, bool there)
    {
        part.Visible = there;
        part.ProcessMode = there ? ProcessModeEnum.Inherit : ProcessModeEnum.Disabled;
    }
}
