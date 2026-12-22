using Godot;
using Ungilded.Props;

namespace Ungilded.World;

/// <summary>
/// One tile of a sluice: a plank board in an iron frame, down across a channel, with a fall of water
/// behind it. <see cref="Open"/> lifts the board and lets the fall show.
/// </summary>
public partial class FieldSluice : Node3D
{
    /// <summary>The prop mesh shader, so the board takes the room's halo like the other props.</summary>
    [Export] public Shader? MeshShader { get; set; }

    [Export] public float LiftMetres { get; set; } = 0.85f;

    /// <summary>Metres the board stands above its shut place.</summary>
    public float Raised => GetNode<Node3D>("%Board").Position.Y;

    public override void _Ready()
    {
        var painter = new DecorPainter(null, null, MeshShader);
        painter.PaintModel(GetNode("%Board"));
        painter.PaintModel(GetNode("%Frame"));
    }

    /// <summary>The water behind the board, in the terrain's water material.</summary>
    public void SetWater(Material water) => GetNode<MeshInstance3D>("%Fall").MaterialOverride = water;

    public void Open(float seconds)
    {
        var board = GetNode<Node3D>("%Board");
        if (seconds <= 0f)
        {
            board.Position = Vector3.Up * LiftMetres;
            return;
        }
        var spray = GetNode<GpuParticles3D>("%Spray");
        spray.Emitting = true;
        var tween = CreateTween();
        tween.TweenProperty(board, "position:y", LiftMetres, seconds)
            .SetTrans(Tween.TransitionType.Quad).SetEase(Tween.EaseType.InOut);
        tween.TweenProperty(spray, "emitting", false, 0f);
    }
}
