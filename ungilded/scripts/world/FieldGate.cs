using System;
using Godot;

namespace Ungilded.World;

/// <summary>
/// One tile of a shut seam: a wall the party cannot walk through, with a reach around it that tells
/// the host when the leader bumps it (<see cref="Bumped"/>), so a line can play. The segment stands
/// one per floor tile of the seam while its exit's gate spot is unplayed, and frees them when it plays.
/// </summary>
public partial class FieldGate : StaticBody3D
{
    public string ScreenId { get; set; } = "";
    public string ExitId { get; set; } = "";

    /// <summary>The body whose touch counts. Null means none does.</summary>
    public Node3D? Leader { get; set; }

    /// <summary>The leader's body reached the wall.</summary>
    public event Action<FieldGate>? Bumped;

    public override void _Ready() => GetNode<Area3D>("%Bump").BodyEntered += OnBodyEntered;

    private void OnBodyEntered(Node3D body)
    {
        if (Leader != null && body == Leader) Bumped?.Invoke(this);
    }
}
