using Godot;

namespace Ungilded.Props;

/// <summary>Rides the standing water over its place and turns slowly on it. When the water has gone it lies still where
/// the scene put it.</summary>
public partial class FloatsOnWater : Node3D
{
    /// <summary>Metres it lies above the surface: more than a wave lifts the water.</summary>
    [Export] public float Clear { get; set; } = 0.03f;

    /// <summary>Degrees it turns in a second while it floats.</summary>
    [Export] public float TurnPerSecond { get; set; } = 3f;

    private float _floor;

    public override void _Ready() => _floor = Position.Y;

    public override void _Process(double delta)
    {
        float ground = GetParentNode3D().GlobalPosition.Y + _floor;
        float at = StandingWater.Over(this) is { } surface ? Mathf.Max(surface + Clear, ground) : ground;
        Position = Position with { Y = at - ground + _floor };
        if (at > ground) RotateY(Mathf.DegToRad(TurnPerSecond) * (float)delta);
    }
}
