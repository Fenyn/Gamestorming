using System;
using Godot;

namespace Ungilded.World;

/// <summary>
/// One tile of a shut seam: a wall the party cannot walk through, with a reach around it that tells
/// the host when the leader bumps it (<see cref="Bumped"/>). It shows nothing itself. The segment
/// stands one per tile of the seam while its exit is shut, under a <see cref="BarredGate"/>.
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

    /// <summary>Let the party through after <paramref name="seconds"/>, while the leaves swing clear.</summary>
    public void Open(float seconds)
    {
        Leader = null;
        CreateTween().TweenCallback(Callable.From(QueueFree)).SetDelay(seconds);
    }

    private void OnBodyEntered(Node3D body)
    {
        if (Leader != null && body == Leader) Bumped?.Invoke(this);
    }
}
