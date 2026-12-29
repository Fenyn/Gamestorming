using Godot;
using Ungilded.Autoload;
using Ungilded.Devices;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>The controller's camera: the right stick orbits, and two buttons zoom.</summary>
public partial class OrbitCameraRig
{
    /// <summary>The shoulder buttons turn the camera. Off where they do something else.</summary>
    [Export] public bool ShouldersTurn { get; set; } = true;

    [Export] public float StickDegreesPerSecond { get; set; } = 150f;
    [Export] public float StickDeadzone { get; set; } = 0.25f;
    [Export] public float TriggerZoomPerSecond { get; set; } = 14f;

    /// <summary>Share of the screen at each edge the controller's cursor may not sit in, and how fast
    /// the view moves to clear it.</summary>
    [Export] public float CursorMargin { get; set; } = 0.2f;
    [Export] public float CursorChase { get; set; } = 3f;

    private bool _stickOrbiting;

    private void PadStep(double delta)
    {
        if (!_camera.Current || DialogueFramed || !InputDevice.PadActive || ModalStack.Instance?.Top is { } top && top is not HudRoot)
        {
            EndStickOrbit();
            return;
        }
        int pad = InputDevice.PadId;
        var stick = new Vector2(Input.GetJoyAxis(pad, JoyAxis.RightX), Input.GetJoyAxis(pad, JoyAxis.RightY));
        if (stick.Length() >= StickDeadzone)
        {
            _stickOrbiting = true;
            float turn = StickDegreesPerSecond * (float)delta / OrbitSensitivity;
            Orbit(new Vector2(-stick.X, stick.Y) * turn);
        }
        else EndStickOrbit();

        float zoom = ZoomHeld(InputNames.ZoomOut, pad) - ZoomHeld(InputNames.ZoomIn, pad);
        if (Mathf.Abs(zoom) >= StickDeadzone) Zoom(zoom * TriggerZoomPerSecond * (float)delta);
    }

    /// <summary>How hard the button is pressed. A trigger gives its travel, any other button all or nothing.</summary>
    private static float ZoomHeld(StringName action, int pad) => Settings.KeyBindings.ButtonOf(action) switch
    {
        PadNavigator.LeftTrigger => Input.GetJoyAxis(pad, JoyAxis.TriggerLeft),
        PadNavigator.RightTrigger => Input.GetJoyAxis(pad, JoyAxis.TriggerRight),
        _ => Input.IsActionPressed(action) ? 1f : 0f,
    };

    private void EndStickOrbit()
    {
        if (!_stickOrbiting) return;
        _stickOrbiting = false;
        OnOrbitReleased();
    }

    /// <summary>Move the view until <paramref name="ground"/> is clear of the screen's edges. The turn
    /// still counts as framed by the game, so the next actor gets the camera as usual.</summary>
    public void KeepInView(Vector3 ground, double delta)
    {
        if (!_camera.Current || IntroPlaying || Flying || Turning) return;
        var screen = GetViewport().GetVisibleRect();
        var safe = screen.Grow(-CursorMargin * Mathf.Min(screen.Size.X, screen.Size.Y));
        if (!_camera.IsPositionBehind(ground) && safe.HasPoint(_camera.UnprojectPosition(ground))) return;
        KillFocus();
        var way = (ground - GlobalPosition) with { Y = 0f };
        GlobalPosition += way * Mathf.Min(1f, CursorChase * (float)delta);
    }
}
