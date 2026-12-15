using System.Threading.Tasks;
using Godot;
using Ungilded.UI;

namespace Ungilded.Dev;

/// <summary>Dialogue framing on the follow camera, and the walker's collider switch.</summary>
public partial class PartyWalkSpike
{
    [Export] public float DialogueDistance { get; set; } = 13f;
    [Export] public Vector2 DialogueShift { get; set; } = new(0f, -0.1f);

    /// <summary>Seconds after a frame or release before the pose is read.</summary>
    [Export] public float DialogueSettleSeconds { get; set; } = 0.6f;

    [Export] public float CompositionTolerance { get; set; } = 0.005f;

    /// <summary>Seconds the walker runs while framed, to show the lead stays zero.</summary>
    [Export] public float DialogueRunSeconds { get; set; } = 0.5f;

    private async Task CheckDialogue()
    {
        float distance = _rig.Distance, yaw = _rig.Yaw;
        var composition = _rig.Composition;
        _rig.FrameDialogue();
        await WaitSeconds(DialogueSettleSeconds);
        Check($"dialogue pushes the camera to {DialogueDistance} m ({_rig.Distance:0.00})",
            Mathf.Abs(_rig.Distance - DialogueDistance) <= DistanceTolerance);
        Check($"dialogue lifts the pivot on screen to {DialogueShift} ({_rig.Composition})",
            _rig.Composition.DistanceTo(DialogueShift) <= CompositionTolerance);

        Input.ParseInputEvent(new InputEventMouseButton { ButtonIndex = MouseButton.WheelUp, Pressed = true });
        Input.ParseInputEvent(new InputEventMouseButton { ButtonIndex = MouseButton.Middle, Pressed = true });
        Input.ParseInputEvent(new InputEventMouseMotion { Relative = DragPixels });
        Input.ParseInputEvent(new InputEventMouseButton { ButtonIndex = MouseButton.Middle, Pressed = false });
        await Rotate(InputNames.RotateRight);
        Check($"framed camera ignores wheel, drag and rotate (yaw {_rig.Yaw:0.0}, distance {_rig.Distance:0.00})",
            Mathf.IsEqualApprox(_rig.Yaw, yaw) && Mathf.Abs(_rig.Distance - DialogueDistance) <= DistanceTolerance);

        await Walk(LeadDirection, DialogueRunSeconds);
        Check($"framed camera has no lead ({_rig.Lead.Length():0.000} m)", _rig.Lead.Length() <= DistanceTolerance);

        _rig.ReleaseDialogue();
        await WaitSeconds(DialogueSettleSeconds);
        Check($"release restores distance {distance:0.00} ({_rig.Distance:0.00}) and composition {composition} ({_rig.Composition})",
            Mathf.Abs(_rig.Distance - distance) <= DistanceTolerance && _rig.Composition.DistanceTo(composition) <= CompositionTolerance);
        await Rotate(InputNames.RotateRight);
        Check($"released camera rotates again (yaw {yaw:0.0} to {_rig.Yaw:0.0})", !Mathf.IsEqualApprox(_rig.Yaw, yaw));
        await Rotate(InputNames.RotateLeft);
    }

    private void CheckCollisionSwitch()
    {
        _walker.SetCollisionEnabled(false);
        bool off = !_walker.CollisionEnabled;
        _walker.SetCollisionEnabled(true);
        Check("walker collider switches off and back on", off && _walker.CollisionEnabled);
    }
}
