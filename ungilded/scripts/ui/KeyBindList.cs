using System;
using System.Collections.Generic;
using Godot;
using Ungilded.Settings;

namespace Ungilded.UI;

/// <summary>
/// The rebindable actions, one <see cref="KeyRow"/> each. Pressing a row listens for
/// the next key: Esc or a click cancels, a key that cannot be bound is named on the row, and any
/// other key binds and saves. A key another action held swaps with it.
/// </summary>
public partial class KeyBindList : VBoxContainer
{
    [Export] public PackedScene RowScene { get; set; } = null!;

    /// <summary>One entry per row, written "action|caption". An entry with no '|' is a heading.</summary>
    [Export] public string[] Rows { get; set; } = Array.Empty<string>();

    [Export] public StringName HeadingVariation { get; set; } = "";

    [Export] public float HeadingHeight { get; set; }

    private readonly List<StringName> _actions = new();
    private KeyRow? _listening;

    public bool Listening => _listening != null;

    public override void _Ready()
    {
        foreach (string entry in Rows)
        {
            int split = entry.IndexOf('|');
            if (split < 0)
            {
                AddChild(new Label
                {
                    Text = entry,
                    ThemeTypeVariation = HeadingVariation,
                    CustomMinimumSize = new Vector2(0f, HeadingHeight),
                    VerticalAlignment = VerticalAlignment.Bottom,
                });
                continue;
            }
            var row = RowScene.Instantiate<KeyRow>();
            row.Action = entry[..split];
            row.Caption = entry[(split + 1)..];
            AddChild(row);
            row.Pressed += Listen;
            _actions.Add(row.Action);
        }
        VisibilityChanged += () => { if (!IsVisibleInTree()) StopListening(); };
    }

    private void Listen(KeyRow row)
    {
        StopListening();
        _listening = row;
        row.ShowText("Press a key");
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
        if (e is not InputEventKey { Pressed: true, Echo: false } key) return;
        GetViewport().SetInputAsHandled();
        if (e.IsActionPressed(InputNames.UiCancel)) StopListening();
        else TryBind(key.Keycode);
    }

    private void TryBind(Key key)
    {
        if (!KeyBindings.CanBind(key))
        {
            _listening!.ShowText($"{OS.GetKeycodeString(key)} is reserved");
            return;
        }
        var row = _listening!;
        _listening = null;
        KeyBindings.Rebind(row.Action, key, _actions);
        var error = UserSettings.Save();
        if (error != Error.Ok) GD.PushWarning($"[Options] Could not save {UserSettings.Path}: {error}");
    }
}
