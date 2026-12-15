using Godot;

namespace Ungilded.Story;

/// <summary>The input the story screens read to advance a line or a page.</summary>
internal static class StoryInput
{
    /// <summary>Godot's built-in accept action: Enter, Space and keypad Enter by default.</summary>
    public const string Advance = "ui_accept";

    public static bool IsAdvanceKey(InputEvent e) => e.IsActionPressed(Advance);

    public static bool IsAdvanceClick(InputEvent e) =>
        e is InputEventMouseButton { ButtonIndex: MouseButton.Left, Pressed: true };

    /// <summary>The mouse input the combat camera reads: right and middle buttons, the wheel, and motion
    /// while right or middle is held. Story overlays over a fight leave these unaccepted, with mouse
    /// filter Pass, so they reach <c>OrbitCameraRig._UnhandledInput</c>.</summary>
    public static bool IsCameraMouse(InputEvent e) => e switch
    {
        InputEventMouseButton b => b.ButtonIndex is MouseButton.Right or MouseButton.Middle
            or MouseButton.WheelUp or MouseButton.WheelDown or MouseButton.WheelLeft or MouseButton.WheelRight,
        InputEventMouseMotion m => (m.ButtonMask & (MouseButtonMask.Right | MouseButtonMask.Middle)) != 0,
        _ => false,
    };
}
