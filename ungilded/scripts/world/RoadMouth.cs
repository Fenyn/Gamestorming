using Godot;

namespace Ungilded.World;

/// <summary>The two stones that stand where a road leaves an open map, and the faint arrow on the road just past them,
/// which fades in while the party's leader is near. −Z points off the map.</summary>
public partial class RoadMouth : Node3D
{
    /// <summary>Metres from the leader to the middle of the road's end within which the arrow shows.</summary>
    [Export] public float ArrowMetres { get; set; } = 4f;

    [Export] public float ArrowFadeSeconds { get; set; } = 1.2f;

    /// <summary>How much of the road's own colour the arrow hides at its strongest, 0 to 1.</summary>
    [Export] public float ArrowStrength { get; set; } = 0.6f;

    [Export] public Node3D[] Stones { get; set; } = System.Array.Empty<Node3D>();

    [Export] public Decal Arrow { get; set; } = null!;

    public Node3D? Leader { get; set; }

    /// <summary>True while the party is held or on the move between maps: no arrow then.</summary>
    public bool Quiet { get; set; }

    private float _shown;

    public override void _Ready() => Show(0f);

    /// <summary>Stand each stone and the arrow on the ground under it.</summary>
    public void Settle(System.Func<Vector3, float> ground)
    {
        foreach (var part in Stones) part.GlobalPosition = part.GlobalPosition with { Y = ground(part.GlobalPosition) };
        Arrow.GlobalPosition = Arrow.GlobalPosition with { Y = ground(Arrow.GlobalPosition) };
    }

    public override void _Process(double delta)
    {
        bool near = !Quiet && Leader != null && IsInstanceValid(Leader) && Leader.GlobalPosition.DistanceTo(GlobalPosition) <= ArrowMetres;
        float goal = near ? 1f : 0f;
        if (_shown != goal) Show(Mathf.MoveToward(_shown, goal, (float)delta / ArrowFadeSeconds));
    }

    private void Show(float share)
    {
        _shown = share;
        Arrow.Visible = share > 0f;
        Arrow.Modulate = Arrow.Modulate with { A = share * ArrowStrength };
    }
}
