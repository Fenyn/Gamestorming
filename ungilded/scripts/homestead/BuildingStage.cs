using System;
using Godot;

namespace Ungilded.Homestead;

/// <summary>One step of a building as it stands on the map: a scaffold, a house, a pen.</summary>
public partial class BuildingStage : Node3D
{
    /// <summary>Where the interact key works.</summary>
    [Export] public FarmPlace[] Places { get; set; } = Array.Empty<FarmPlace>();

    /// <summary>Where the party gets up in the morning. Empty for a building nobody sleeps in.</summary>
    [Export] public Node3D[] Beds { get; set; } = Array.Empty<Node3D>();

    /// <summary>Shown after dark: lit windows and lamps.</summary>
    [Export] public Node3D[] Night { get; set; } = Array.Empty<Node3D>();

    /// <summary>Shown while there is something to take.</summary>
    [Export] public Node3D[] Ready { get; set; } = Array.Empty<Node3D>();

    public bool Dark
    {
        set { foreach (var lit in Night) lit.Visible = value; }
    }

    public void ShowWaiting(int count)
    {
        foreach (var thing in Ready) thing.Visible = count > 0;
        foreach (var place in Places)
            if (place.Use == FarmPlaceUse.Collect) place.Shut = count == 0;
    }
}
