using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Settings;

/// <summary>
/// The player's changes to the input map. An action the player rebinds holds that one key; its
/// gamepad events stay. The project's input map is the default, and only changes are saved.
/// </summary>
public static class KeyBindings
{
    private const string Section = "keys";

    /// <summary>Actions that always hold their project keys, so a menu can be left and a prompt
    /// answered whatever else is bound.</summary>
    private static readonly StringName[] FixedActions =
        { "ui_cancel", "ui_accept", "combat_confirm", "combat_decline", "dev_jump_menu" };

    private static readonly Dictionary<StringName, Key> Overrides = new();

    /// <summary>Raised after the input map changes.</summary>
    public static event Action? Changed;

    /// <summary>The first key bound to <paramref name="action"/>, or None.</summary>
    public static Key KeyOf(StringName action) => KeysOf(action).FirstOrDefault(Key.None);

    private static IEnumerable<Key> KeysOf(StringName action)
        => InputMap.ActionGetEvents(action).OfType<InputEventKey>().Select(CodeOf);

    private static Key CodeOf(InputEventKey key) => key.Keycode != Key.None
        ? key.Keycode
        : DisplayServer.KeyboardGetKeycodeFromPhysical(key.PhysicalKeycode);

    /// <summary>False for the keys of <see cref="FixedActions"/>, the digits and the two keys that
    /// clear a hotkey (all read by the combat menu's hotkeys), and the bug reporter's F1.</summary>
    public static bool CanBind(Key key)
        => key is not (Key.None or Key.Backspace or Key.Delete or Key.F1 or (>= Key.Key0 and <= Key.Key9) or (>= Key.Kp0 and <= Key.Kp9))
           && !FixedActions.Any(a => a != "ui_accept" && KeysOf(a).Contains(key));

    /// <summary>Bind <paramref name="action"/> to <paramref name="key"/>. An action of
    /// <paramref name="group"/> that held the key takes this action's old one.</summary>
    public static bool Rebind(StringName action, Key key, IEnumerable<StringName> group)
    {
        if (!CanBind(key)) return false;
        Key old = KeyOf(action);
        foreach (var other in group.Where(a => a != action && KeysOf(a).Contains(key)).ToList())
            Assign(other, KeyOf(other) == key ? old : KeyOf(other));
        Assign(action, key);
        Changed?.Invoke();
        return true;
    }

    private static void Assign(StringName action, Key key)
    {
        foreach (var held in InputMap.ActionGetEvents(action).OfType<InputEventKey>())
            InputMap.ActionEraseEvent(action, held);
        InputMap.ActionAddEvent(action, new InputEventKey { Keycode = key });
        Overrides[action] = key;
    }

    public static void RestoreDefaults()
    {
        if (Overrides.Count == 0) return;
        Overrides.Clear();
        InputMap.LoadFromProjectSettings();
        Changed?.Invoke();
    }

    /// <summary>Replace the current binds with the file's.</summary>
    public static void Read(ConfigFile file)
    {
        RestoreDefaults();
        if (!file.HasSection(Section)) return;
        foreach (string action in file.GetSectionKeys(Section))
        {
            var key = (Key)file.GetValue(Section, action).AsInt64();
            if (InputMap.HasAction(action) && CanBind(key)) Assign(action, key);
        }
        Changed?.Invoke();
    }

    public static void Write(ConfigFile file)
    {
        foreach (var (action, key) in Overrides) file.SetValue(Section, action, (long)key);
    }

    /// <summary>Run <paramref name="refresh"/> now and after every change while
    /// <paramref name="node"/> is in the tree. For anything that shows a key.</summary>
    public static void Watch(Node node, Action refresh)
    {
        node.TreeEntered += () =>
        {
            Changed += refresh;
            refresh();
        };
        node.TreeExiting += () => Changed -= refresh;
        if (node.IsInsideTree()) Changed += refresh;
        refresh();
    }
}
