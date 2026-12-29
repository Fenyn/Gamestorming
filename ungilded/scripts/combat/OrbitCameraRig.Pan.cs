using Godot;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>The combat pan on the walk keys and the board clamp on focus targets. Both are off while following.</summary>
public partial class OrbitCameraRig
{
    /// <summary>Key pan speed in meters/second at the ground plane.</summary>
    [Export] public float PanSpeed { get; set; } = 10f;

    /// <summary>The walk keys pan the pivot across the ground plane, camera-relative (up = screen-up).</summary>
    private void PanStep(double delta)
    {
        if (!_camera.Current || Devices.InputDevice.PadActive) return;
        var pan = Input.GetVector(InputNames.WalkLeft, InputNames.WalkRight, InputNames.WalkUp, InputNames.WalkDown);
        if (pan == Vector2.Zero) return;

        Pan(pan.Normalized() * PanSpeed * (float)delta);
    }

    /// <summary>Manual pan by a screen-relative ground offset (X right, Y down). Takes framing away
    /// from the presenter's follow until the next turn start.</summary>
    public void Pan(Vector2 pan)
    {
        RestorePlanningView(true);
        KillFocus();
        _userPanned = true;
        float yawRad = Mathf.DegToRad(_yaw);
        // Camera looks toward -offset; screen-up on the ground plane is the yaw-forward direction.
        var forward = new Vector3(-Mathf.Sin(yawRad), 0f, -Mathf.Cos(yawRad));
        var right = new Vector3(-forward.Z, 0f, forward.X);
        GlobalPosition += forward * -pan.Y + right * pan.X;
    }

    private Vector3 ClampToBoard(Vector3 target)
    {
        if (!_hasBoard || Following) return target;
        return new Vector3(
            Mathf.Clamp(target.X, _boardMin.X, _boardMax.X),
            target.Y,
            Mathf.Clamp(target.Z, _boardMin.Z, _boardMax.Z));
    }
}
