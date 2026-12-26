using Godot;
using Ungilded.Props;

namespace Ungilded.World;

/// <summary>
/// The barred gate on a seam that takes a key: stone piers and a lintel from wall to wall, a fixed
/// grate over the channel and two leaves over the walk. <see cref="Open"/> swings the leaves away
/// from the party on their hinges, and they stay open. It only shows the gate; the
/// <see cref="FieldGate"/> tiles of the seam stop the party. The origin is the middle of the exit
/// tile's outer edge, on the floor, with +Z the way out.
/// </summary>
public partial class BarredGate : Node3D
{
    /// <summary>The prop mesh shader, so the gate takes the room's halo like the other props.</summary>
    [Export] public Shader? MeshShader { get; set; }

    /// <summary>Degrees each leaf turns from shut to open.</summary>
    [Export] public float OpenDegrees { get; set; } = 84f;
    [Export] public float SwingSeconds { get; set; } = 1.1f;

    /// <summary>Seconds the second leaf starts after the one with the lock.</summary>
    [Export] public float SecondLeafDelay { get; set; } = 0.18f;

    public string ScreenId { get; set; } = "";
    public string ExitId { get; set; } = "";
    public bool IsOpen { get; private set; }

    /// <summary>What stands over a cut wall's stub: everything but the pier bases and the foot of the
    /// grate. An open gate hides it while the wall beside it is cut.</summary>
    public Node3D Upper => GetNode<Node3D>("%Upper");

    /// <summary>A point in the wall tile the gate is fixed to, for the cutaway.</summary>
    public Vector3 WallPoint => GetNode<Node3D>("%Wall").GlobalPosition;

    /// <summary>Degrees the leaf with the lock has turned from shut.</summary>
    public float Swing => Mathf.Abs(LockLeaf.RotationDegrees.Y);

    private Node3D LockLeaf => GetNode<Node3D>("%LockLeaf");
    private Node3D PlainLeaf => GetNode<Node3D>("%PlainLeaf");

    public override void _Ready() => new DecorPainter(null, null, MeshShader).PaintModel(this);

    /// <summary>Swing the leaves open, or stand them open at once.</summary>
    public void Open(bool atOnce = false)
    {
        if (IsOpen) return;
        IsOpen = true;
        if (!atOnce) Audio.SoundBoard.Instance?.Play("gate_open");
        Turn(LockLeaf, -OpenDegrees, atOnce, 0f);
        Turn(PlainLeaf, OpenDegrees, atOnce, SecondLeafDelay);
    }

    private void Turn(Node3D leaf, float degrees, bool atOnce, float delay)
    {
        float to = leaf.RotationDegrees.Y + degrees;
        if (atOnce)
        {
            leaf.RotationDegrees = new Vector3(0f, to, 0f);
            return;
        }
        CreateTween().TweenProperty(leaf, "rotation_degrees:y", to, SwingSeconds).SetDelay(delay)
            .SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.InOut);
    }
}
