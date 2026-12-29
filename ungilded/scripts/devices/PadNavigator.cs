using System.Collections.Generic;
using Godot;
using Ungilded.UI;

namespace Ungilded.Devices;

/// <summary>
/// Turns the left stick into clean menu presses, and repeats a held direction. The stick is kept off
/// the ui_ actions themselves: every small change of a tilted stick would count as another press.
/// A trigger has the same trouble, so a pull is sent on as one press of a button no controller has.
/// </summary>
public partial class PadNavigator : Node
{
    [Export] public float PressAt { get; set; } = 0.6f;
    [Export] public float ReleaseAt { get; set; } = 0.4f;
    [Export] public float FirstRepeat { get; set; } = 0.4f;
    [Export] public float NextRepeat { get; set; } = 0.11f;

    /// <summary>The buttons the triggers press. The input map and the saved binds hold these numbers.</summary>
    public const JoyButton LeftTrigger = (JoyButton)126, RightTrigger = (JoyButton)127;

    private static readonly StringName Up = InputNames.UiUp, Down = InputNames.UiDown,
        Left = InputNames.UiLeft, Right = InputNames.UiRight;

    private static readonly Dictionary<JoyButton, StringName> DPad = new()
    {
        [JoyButton.DpadUp] = Up, [JoyButton.DpadDown] = Down, [JoyButton.DpadLeft] = Left, [JoyButton.DpadRight] = Right,
    };

    private Vector2 _stick;
    private StringName? _stickDirection, _held;
    private bool _leftTrigger, _rightTrigger;
    private double _wait;

    public override void _Ready()
    {
        GetTree().Root.WindowInput += OnWindowInput;
        InputDevice.Changed += LetGo;
    }

    public override void _ExitTree()
    {
        GetTree().Root.WindowInput -= OnWindowInput;
        InputDevice.Changed -= LetGo;
    }

    private void LetGo()
    {
        if (InputDevice.PadActive) return;
        Trigger(ref _leftTrigger, 0f, LeftTrigger);
        Trigger(ref _rightTrigger, 0f, RightTrigger);
        _held = _stickDirection = null;
        _stick = Vector2.Zero;
    }

    public override void _Process(double delta)
    {
        if (_held == null) return;
        _wait -= delta;
        if (_wait > 0) return;
        _wait = NextRepeat;
        Press(_held);
    }

    private void OnWindowInput(InputEvent e)
    {
        switch (e)
        {
            case InputEventJoypadButton button when DPad.TryGetValue(button.ButtonIndex, out var direction):
                if (button.Pressed) Hold(direction);
                else if (_held == direction) _held = null;
                break;
            case InputEventJoypadMotion motion:
                ReadAxis(motion);
                break;
        }
    }

    private void ReadAxis(InputEventJoypadMotion motion)
    {
        switch (motion.Axis)
        {
            case JoyAxis.LeftX: _stick.X = motion.AxisValue; break;
            case JoyAxis.LeftY: _stick.Y = motion.AxisValue; break;
            case JoyAxis.TriggerLeft: Trigger(ref _leftTrigger, motion.AxisValue, LeftTrigger); return;
            case JoyAxis.TriggerRight: Trigger(ref _rightTrigger, motion.AxisValue, RightTrigger); return;
            default: return;
        }
        var next = Direction();
        if (next == _stickDirection) return;
        if (_held == _stickDirection) _held = null;
        _stickDirection = next;
        if (next == null) return;
        Hold(next);
        Press(next);
    }

    private StringName? Direction()
    {
        float reach = Mathf.Max(Mathf.Abs(_stick.X), Mathf.Abs(_stick.Y));
        if (reach < (_stickDirection == null ? PressAt : ReleaseAt)) return null;
        // Near a diagonal the stick keeps the direction it had.
        if (_stickDirection != null && Mathf.Abs(Mathf.Abs(_stick.X) - Mathf.Abs(_stick.Y)) < 0.15f) return _stickDirection;
        return Mathf.Abs(_stick.X) > Mathf.Abs(_stick.Y) ? _stick.X < 0 ? Left : Right : _stick.Y < 0 ? Up : Down;
    }

    private void Trigger(ref bool down, float value, JoyButton button)
    {
        if (down ? value >= ReleaseAt : value < PressAt) return;
        down = !down;
        Input.ParseInputEvent(new InputEventJoypadButton { ButtonIndex = button, Pressed = down, Device = Mathf.Max(0, InputDevice.PadId) });
    }

    private void Hold(StringName direction)
    {
        _held = direction;
        _wait = FirstRepeat;
    }

    private void Press(StringName action)
        => GetTree().Root.PushInput(new InputEventAction { Action = action, Pressed = true });
}
