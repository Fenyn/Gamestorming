using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Devices;

namespace Ungilded.Settings;

/// <summary>
/// The player's changes to the input map, for the keyboard and for the controller. An action the
/// player rebinds holds that one key or button, and its binding on the other device stays. The
/// project's input map is the default, and only changes are saved. <see cref="BindContexts"/> lists
/// what can be bound.
/// </summary>
public static class KeyBindings
{
    private const string KeySection = "keys", ButtonSection = "buttons";

    /// <summary>Actions that always hold their project keys, so a menu can be left and a prompt
    /// answered whatever else is bound.</summary>
    private static readonly StringName[] FixedActions =
        { "ui_cancel", "ui_accept", "combat_confirm", "combat_decline", "dev_jump_menu" };

    /// <summary>Accept, Back, the pause menu and the directions, which work the menus.</summary>
    private static readonly JoyButton[] FixedButtons =
    {
        JoyButton.A, JoyButton.B, JoyButton.Start, JoyButton.Guide,
        JoyButton.DpadUp, JoyButton.DpadDown, JoyButton.DpadLeft, JoyButton.DpadRight,
    };

    /// <summary>What the player has bound, as the number of a <see cref="Key"/> or a <see cref="JoyButton"/>.</summary>
    private static readonly Dictionary<StringName, long> KeyOverrides = new(), ButtonOverrides = new();

    /// <summary>Raised after the input map changes, and after the player changes device.</summary>
    public static event Action? Changed;

    /// <summary>Refresh every caption for the device now in use.</summary>
    internal static void NotifyDevice() => Changed?.Invoke();

    /// <summary>The first key bound to <paramref name="action"/>, or None.</summary>
    public static Key KeyOf(StringName action) => (Key)First(action, false);

    /// <summary>The first button bound to <paramref name="action"/> that the player may change, or
    /// Invalid. A trigger has a button of its own (<see cref="PadNavigator.LeftTrigger"/>).</summary>
    public static JoyButton ButtonOf(StringName action) => (JoyButton)First(action, true);

    public static bool CanRebind(StringName action, bool pad) => BindContexts.For(pad).ContainsKey(action);

    private static long None(bool pad) => pad ? (long)JoyButton.Invalid : (long)Key.None;

    private static IEnumerable<long> Held(StringName action, bool pad) => pad
        ? InputMap.ActionGetEvents(action).OfType<InputEventJoypadButton>().Select(e => e.ButtonIndex).Where(b => !FixedButtons.Contains(b)).Select(b => (long)b)
        : InputMap.ActionGetEvents(action).OfType<InputEventKey>().Select(CodeOf).Select(k => (long)k);

    private static long First(StringName action, bool pad) => Held(action, pad).FirstOrDefault(None(pad));

    private static Key CodeOf(InputEventKey key) => key.Keycode != Key.None
        ? key.Keycode
        : DisplayServer.KeyboardGetKeycodeFromPhysical(key.PhysicalKeycode);

    /// <summary>False for the keys of <see cref="FixedActions"/>, the bug reporter's F1, and, where the
    /// combat menu's hotkeys are read, the digits and the two keys that clear a hotkey.</summary>
    private static bool CanHold(StringName action, long code, bool pad)
    {
        if (code == None(pad)) return false;
        if (pad) return !FixedButtons.Contains((JoyButton)code) && PadGlyphs.HasPicture((JoyButton)code);
        var key = (Key)code;
        bool hotkey = key is Key.Backspace or Key.Delete or (>= Key.Key0 and <= Key.Key9) or (>= Key.Kp0 and <= Key.Kp9);
        return key != Key.F1 && !(hotkey && BindContexts.ReadsDigits(action))
            && !FixedActions.Any(a => a != "ui_accept" && Held(a, false).Contains(code));
    }

    public static bool Rebind(StringName action, Key key) => Rebind(action, (long)key, false);

    public static bool Rebind(StringName action, JoyButton button) => Rebind(action, (long)button, true);

    /// <summary>Bind <paramref name="action"/>. An action read in the same place that held the key or
    /// button takes this action's old one, and so on along the chain. Returns false, and changes
    /// nothing, when one of them cannot hold what it would get.</summary>
    private static bool Rebind(StringName action, long code, bool pad)
    {
        var places = BindContexts.For(pad);
        if (!places.ContainsKey(action)) return false;
        var plan = new Dictionary<StringName, long> { [action] = code };
        var open = new Queue<(StringName Action, long Lost)>();
        open.Enqueue((action, First(action, pad)));
        while (open.TryDequeue(out var step))
        {
            long gained = plan[step.Action];
            foreach (var (other, place) in places)
            {
                if (plan.ContainsKey(other) || (place & places[step.Action]) == 0 || !Held(other, pad).Contains(gained)) continue;
                // A spare key that is taken is dropped.
                bool spare = First(other, pad) != gained;
                plan[other] = spare ? First(other, pad) : step.Lost;
                if (!spare) open.Enqueue((other, gained));
            }
        }
        if (plan.Any(change => !CanHold(change.Key, change.Value, pad))) return false;
        foreach (var (changed, to) in plan) Assign(changed, to, pad);
        Changed?.Invoke();
        return true;
    }

    private static void Assign(StringName action, long code, bool pad)
    {
        foreach (var held in InputMap.ActionGetEvents(action))
            if (pad ? held is InputEventJoypadButton button && !FixedButtons.Contains(button.ButtonIndex) : held is InputEventKey)
                InputMap.ActionEraseEvent(action, held);
        InputMap.ActionAddEvent(action, pad
            ? new InputEventJoypadButton { ButtonIndex = (JoyButton)code, Device = AnyDevice }
            : new InputEventKey { Keycode = (Key)code, Device = AnyDevice });
        (pad ? ButtonOverrides : KeyOverrides)[action] = code;
    }

    /// <summary>The input map's mark for an event from any keyboard or controller.</summary>
    private const int AnyDevice = -1;

    /// <summary>Put both devices back to the project's bindings.</summary>
    public static void RestoreDefaults()
    {
        if (KeyOverrides.Count + ButtonOverrides.Count == 0) return;
        KeyOverrides.Clear();
        ButtonOverrides.Clear();
        InputMap.LoadFromProjectSettings();
        Changed?.Invoke();
    }

    /// <summary>Replace the current binds with the file's.</summary>
    public static void Read(ConfigFile file)
    {
        RestoreDefaults();
        Read(file, KeySection, false);
        Read(file, ButtonSection, true);
        if (KeyOverrides.Count + ButtonOverrides.Count > 0) Changed?.Invoke();
    }

    private static void Read(ConfigFile file, string section, bool pad)
    {
        if (!file.HasSection(section)) return;
        foreach (string action in file.GetSectionKeys(section))
        {
            long code = file.GetValue(section, action).AsInt64();
            if (InputMap.HasAction(action) && CanRebind(action, pad) && CanHold(action, code, pad)) Assign(action, code, pad);
        }
    }

    public static void Write(ConfigFile file)
    {
        foreach (var (action, key) in KeyOverrides) file.SetValue(KeySection, action, key);
        foreach (var (action, button) in ButtonOverrides) file.SetValue(ButtonSection, action, button);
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
