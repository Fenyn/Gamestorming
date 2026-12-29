using System;
using Godot;
using Ungilded.Settings;

namespace Ungilded.Devices;

/// <summary>
/// Knows whether the player holds the controller or the mouse and keyboard, and switches on the first
/// deliberate input from the other one. It listens on the window's input signal, which fires before
/// any node gets the event, so captions and focus are right for the press that caused the switch.
/// </summary>
public partial class InputDevice : Node
{
    public static InputDevice? Instance { get; private set; }

    /// <summary>True while the controller is in use.</summary>
    public static bool PadActive { get; private set; }

    /// <summary>Whose button names to show.</summary>
    public static PadFamily Family { get; private set; } = PadFamily.Xbox;

    /// <summary>Joypad id last used, or -1 before the first press.</summary>
    public static int PadId { get; private set; } = -1;

    /// <summary>What the pointer was on when the controller took over.</summary>
    public static Control? Hovered { get; private set; }

    /// <summary>Raised after the captions show the new device.</summary>
    public static event Action? Changed;

    /// <summary>Stick or trigger travel that counts as deliberate.</summary>
    [Export] public float AxisWake { get; set; } = 0.5f;

    /// <summary>Mouse travel in pixels that counts as deliberate, and how fast unused travel fades.</summary>
    [Export] public float MouseWake { get; set; } = 14f;
    [Export] public float MouseFadePerSecond { get; set; } = 40f;

    private float _mouseTravel;
    private ulong _interactFrame = ulong.MaxValue;

    public override void _EnterTree() => Instance = this;

    public override void _ExitTree()
    {
        if (ReferenceEquals(Instance, this)) Instance = null;
        Input.JoyConnectionChanged -= OnJoyConnection;
        GetTree().Root.WindowInput -= OnWindowInput;
    }

    public override void _Ready()
    {
        Input.JoyConnectionChanged += OnJoyConnection;
        GetTree().Root.WindowInput += OnWindowInput;
    }

    public override void _Process(double delta)
        => _mouseTravel = Mathf.Max(0f, _mouseTravel - MouseFadePerSecond * (float)delta);

    /// <summary>True for the frame in which the interact button went down and no screen used it. A
    /// controller's button also advances talk and presses menus, so spots ask here.</summary>
    public static bool InteractPressed => PadActive
        ? Instance != null && Instance._interactFrame == Engine.GetProcessFrames()
        : Input.IsActionJustPressed(UI.InputNames.Interact);

    /// <summary>Autoloads get unhandled input last, so a press that arrives here is unused.</summary>
    public override void _UnhandledInput(InputEvent e)
    {
        if (e is InputEventJoypadButton && e.IsActionPressed(UI.InputNames.Interact))
            _interactFrame = Engine.GetProcessFrames();
    }

    private void OnWindowInput(InputEvent e)
    {
        switch (e)
        {
            case InputEventJoypadButton { Pressed: true } button:
                UsePad(button.Device);
                break;
            case InputEventJoypadMotion motion when Mathf.Abs(motion.AxisValue) >= AxisWake:
                UsePad(motion.Device);
                break;
            case InputEventKey { Pressed: true, Echo: false }:
            case InputEventMouseButton { Pressed: true }:
                UseKeyboard();
                break;
            case InputEventMouseMotion move when PadActive:
                _mouseTravel += move.Relative.Length();
                if (_mouseTravel >= MouseWake) UseKeyboard();
                break;
        }
    }

    private void OnJoyConnection(long device, bool connected)
    {
        if (!connected && device == PadId) UseKeyboard();
    }

    private void UsePad(int device)
    {
        bool same = PadActive && device == PadId;
        if (same) return;
        PadId = device;
        Family = PadGlyphs.FamilyOf(Input.GetJoyName(device));
        Switch(true);
    }

    private void UseKeyboard()
    {
        if (PadActive) Switch(false);
    }

    private void Switch(bool pad)
    {
        PadActive = pad;
        Hovered = pad ? GetTree().Root.GuiGetHoveredControl() : null;
        _mouseTravel = 0f;
        Input.MouseMode = pad ? Input.MouseModeEnum.Hidden : Input.MouseModeEnum.Visible;
        if (pad) GetTree().Root.NotifyMouseExited();
        else GetTree().Root.NotifyMouseEntered();
        KeyBindings.NotifyDevice();
        Changed?.Invoke();
    }

    /// <summary>Run <paramref name="refresh"/> after every switch while <paramref name="node"/> is in
    /// the tree.</summary>
    public static void Watch(Node node, Action refresh)
    {
        node.TreeEntered += () => Changed += refresh;
        node.TreeExiting += () => Changed -= refresh;
        if (node.IsInsideTree()) Changed += refresh;
    }
}
