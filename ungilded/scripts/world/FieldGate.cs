using System;
using Godot;
using Ungilded.Props;

namespace Ungilded.World;

/// <summary>
/// One tile of a shut seam: iron bars the party cannot walk through, with a reach around them that
/// tells the host when the leader bumps them (<see cref="Bumped"/>). The segment stands one per tile
/// of the seam while its exit is shut. <see cref="Open"/> drops the wall at once and sinks the bars.
/// </summary>
public partial class FieldGate : StaticBody3D
{
    /// <summary>The prop mesh shader, so the bars take the room's halo like the other props.</summary>
    [Export] public Shader? MeshShader { get; set; }

    [Export] public float SinkMetres { get; set; } = 1.7f;
    [Export] public float SinkSeconds { get; set; } = 0.7f;

    public string ScreenId { get; set; } = "";
    public string ExitId { get; set; } = "";

    /// <summary>True for a wall with no bars, which only turns the party back.</summary>
    public bool Bare { get; set; }

    /// <summary>True on the tile that shows the lock.</summary>
    public bool HasLock { get; set; }

    /// <summary>The body whose touch counts. Null means none does.</summary>
    public Node3D? Leader { get; set; }

    /// <summary>The leader's body reached the wall.</summary>
    public event Action<FieldGate>? Bumped;

    public override void _Ready()
    {
        GetNode<Area3D>("%Bump").BodyEntered += OnBodyEntered;
        if (Bare) GetNode<Node3D>("%Bars").Visible = false;
        GetNode<Node3D>("%Lock").Visible = HasLock;
        new DecorPainter(null, null, MeshShader).PaintModel(GetNode("%Bars"));
    }

    /// <summary>Let the party through, sink the bars into the floor and free the gate.</summary>
    public void Open()
    {
        GetNode<CollisionShape3D>("%Wall").SetDeferred(CollisionShape3D.PropertyName.Disabled, true);
        Leader = null;
        var bars = GetNode<Node3D>("%Bars");
        var tween = CreateTween();
        tween.TweenProperty(bars, "position:y", bars.Position.Y - SinkMetres, SinkSeconds)
            .SetTrans(Tween.TransitionType.Quad).SetEase(Tween.EaseType.In);
        tween.TweenCallback(Callable.From(QueueFree));
    }

    private void OnBodyEntered(Node3D body)
    {
        if (Leader != null && body == Leader) Bumped?.Invoke(this);
    }
}
