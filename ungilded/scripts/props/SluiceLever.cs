using Godot;

namespace Ungilded.Props;

/// <summary>The sluice lever on its wall: a fixed plate with a handle that turns about the plate's
/// hub. The model faces -Z, so a positive turn swings the handle clockwise for the party.</summary>
public partial class SluiceLever : Node3D
{
    [Export] public Node3D? Handle { get; set; }

    /// <summary>How far the handle turns when pulled. More than 115 puts the knob into the floor at
    /// the size and height the sewer hangs it.</summary>
    [Export] public float PullDegrees { get; set; } = 105f;

    /// <summary>Swing the handle down over <paramref name="seconds"/>, or at once at 0.</summary>
    public void Pull(float seconds)
    {
        if (Handle == null) return;
        var pulled = Vector3.Back * PullDegrees;
        if (seconds <= 0f)
        {
            Handle.RotationDegrees = pulled;
            return;
        }
        Handle.CreateTween().SetTrans(Tween.TransitionType.Back).SetEase(Tween.EaseType.Out)
            .TweenProperty(Handle, "rotation_degrees", pulled, seconds);
    }
}
