using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Devices;
using Ungilded.Settings;

namespace Ungilded.UI;

/// <summary>
/// The rebindable actions, one <see cref="KeyRow"/> each, for the keyboard or for the controller. The
/// list follows the device in use, and the row at the top turns to the other one. Pressing a row
/// listens for the next key or button: Esc, Back or a click cancels, one that cannot be bound is named
/// on the row, and any other binds and saves. An action that held it swaps with this one.
/// </summary>
public partial class KeyBindList : VBoxContainer
{
    [Export] public PackedScene RowScene { get; set; } = null!;

    /// <summary>Picks the device listed. Its choices are the keyboard, then the controller.</summary>
    [Export] public OptionRow Device { get; set; } = null!;

    /// <summary>One entry per row, written "action|caption". An entry with no '|' is a heading.</summary>
    [Export] public string[] Rows { get; set; } = Array.Empty<string>();

    [Export] public StringName HeadingVariation { get; set; } = "";

    [Export] public float HeadingHeight { get; set; }

    private readonly List<(Label Heading, List<KeyRow> Rows)> _groups = new();
    private KeyRow? _listening;
    private bool _pad;

    public bool Listening => _listening != null;

    public override void _Ready()
    {
        foreach (string entry in Rows)
        {
            int split = entry.IndexOf('|');
            if (split < 0)
            {
                var heading = new Label
                {
                    Text = entry,
                    ThemeTypeVariation = HeadingVariation,
                    CustomMinimumSize = new Vector2(0f, HeadingHeight),
                    VerticalAlignment = VerticalAlignment.Bottom,
                };
                AddChild(heading);
                _groups.Add((heading, new()));
                continue;
            }
            var row = RowScene.Instantiate<KeyRow>();
            row.Action = entry[..split];
            row.Caption = entry[(split + 1)..];
            AddChild(row);
            row.Pressed += Listen;
            _groups[^1].Rows.Add(row);
        }
        Device.Picked += index => ShowDevice(index == 1);
        InputDevice.Watch(this, FollowDevice);
        VisibilityChanged += () => { if (IsVisibleInTree()) FollowDevice(); else StopListening(); };
        ShowDevice(InputDevice.PadActive);
    }

    /// <summary>The press that binds can also be the one that changes device, so a row that listens
    /// keeps its list.</summary>
    private void FollowDevice()
    {
        if (!Listening) ShowDevice(InputDevice.PadActive);
    }

    private void ShowDevice(bool pad)
    {
        StopListening();
        _pad = pad;
        Device.Show(pad ? 1 : 0);
        var lit = GetViewport().GuiGetFocusOwner();
        foreach (var (heading, rows) in _groups)
        {
            foreach (var row in rows) row.ShowDevice(pad);
            heading.Visible = rows.Any(row => row.Visible);
        }
        if (lit is KeyRow { Visible: false } gone && IsAncestorOf(gone)) Device.GrabFocus();
    }

    private void Listen(KeyRow row)
    {
        StopListening();
        _listening = row;
        row.ShowText(_pad ? "Press a button" : "Press a key");
    }

    public void StopListening()
    {
        _listening?.ShowKey();
        _listening = null;
    }

    public override void _Input(InputEvent e)
    {
        if (_listening == null) return;
        if (e is InputEventMouseButton { Pressed: true })
        {
            StopListening();
            return;
        }
        if (e is not (InputEventKey or InputEventJoypadButton or InputEventAction)) return;
        GetViewport().SetInputAsHandled();
        if (e is InputEventAction || !e.IsPressed() || e.IsEcho()) return;
        if (e.IsActionPressed(InputNames.UiCancel)) StopListening();
        else if (e is InputEventKey key && !_pad)
            TryBind(KeyBindings.Rebind(_listening.Action, key.Keycode), OS.GetKeycodeString(key.Keycode));
        else if (e is InputEventJoypadButton button && _pad)
            TryBind(KeyBindings.Rebind(_listening.Action, button.ButtonIndex), PadGlyphs.Text(button.ButtonIndex));
    }

    private void TryBind(bool bound, string name)
    {
        if (!bound)
        {
            _listening!.ShowText($"{name} is reserved");
            return;
        }
        StopListening();
        var error = UserSettings.Save();
        if (error != Error.Ok) GD.PushWarning($"[Options] Could not save {UserSettings.Path}: {error}");
        if (_pad != InputDevice.PadActive) FollowDevice();
    }
}
