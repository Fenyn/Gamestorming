using System;
using System.Linq;
using Godot;

namespace Ungilded.Devices;

/// <summary>Which maker's button names a controller carries.</summary>
public enum PadFamily { Xbox, PlayStation, Nintendo }

/// <summary>The pictures of the InputPrompts font, in codepoint order from
/// <see cref="PadGlyphs.First"/>. tools/input_prompts/build_font.py writes the same order.</summary>
public enum PadGlyph
{
    A, B, X, Y, Cross, Circle, Square, Triangle, Lb, Rb, Lt, Rt, L1, R1, L2, R2, L, R, Zl, Zr,
    Menu, View, Options, Create, Plus, Minus, LeftStick, RightStick, LeftStickPress, RightStickPress, DPad,
}

/// <summary>Turns an input action into the picture of the controller button that does it. Position
/// decides the meaning: the bottom button is the same action on every controller.</summary>
public static class PadGlyphs
{
    public const int First = 0xE900;

    /// <summary>Written before a <see cref="PadGlyph"/> name where a caption shows a stick or trigger
    /// that no action holds.</summary>
    public const string TokenPrefix = "pad:";

    public static PadFamily FamilyOf(string joyName)
    {
        string name = joyName.ToLowerInvariant();
        bool Has(params string[] parts) => parts.Any(name.Contains);
        if (Has("xbox", "xinput", "x-box")) return PadFamily.Xbox;
        if (Has("nintendo", "switch", "joy-con", "pro controller")) return PadFamily.Nintendo;
        return Has("playstation", "ps3", "ps4", "ps5", "dualshock", "dualsense", "sony", "wireless controller")
            ? PadFamily.PlayStation : PadFamily.Xbox;
    }

    /// <summary>The button of <paramref name="action"/>, or of a "pad:" token. Empty when the
    /// controller has no button for it.</summary>
    public static string Label(StringName action)
    {
        string text = action.ToString();
        if (text.StartsWith(TokenPrefix))
            return Enum.TryParse(text[TokenPrefix.Length..], out PadGlyph named) ? Text(ForFamily(named)) : "";
        if (!InputMap.HasAction(action)) return "";
        foreach (var e in InputMap.ActionGetEvents(action))
        {
            PadGlyph? glyph = e switch
            {
                InputEventJoypadButton button => Of(button.ButtonIndex),
                InputEventJoypadMotion motion => Of(motion.Axis),
                _ => null,
            };
            if (glyph != null) return Text(ForFamily(glyph.Value));
        }
        return "";
    }

    public static bool HasPicture(JoyButton button) => Of(button) != null;

    /// <summary>The picture of a button on the controller in use, or empty.</summary>
    public static string Text(JoyButton button) => Of(button) is { } glyph ? Text(ForFamily(glyph)) : "";

    public static string Text(PadGlyph glyph) => ((char)(First + (int)glyph)).ToString();

    private static PadGlyph? Of(JoyButton button) => button switch
    {
        JoyButton.A => PadGlyph.A,
        JoyButton.B => PadGlyph.B,
        JoyButton.X => PadGlyph.X,
        JoyButton.Y => PadGlyph.Y,
        JoyButton.LeftShoulder => PadGlyph.Lb,
        JoyButton.RightShoulder => PadGlyph.Rb,
        JoyButton.Start => PadGlyph.Menu,
        JoyButton.Back => PadGlyph.View,
        JoyButton.LeftStick => PadGlyph.LeftStickPress,
        JoyButton.RightStick => PadGlyph.RightStickPress,
        PadNavigator.LeftTrigger => PadGlyph.Lt,
        PadNavigator.RightTrigger => PadGlyph.Rt,
        JoyButton.DpadUp or JoyButton.DpadDown or JoyButton.DpadLeft or JoyButton.DpadRight => PadGlyph.DPad,
        _ => null,
    };

    private static PadGlyph? Of(JoyAxis axis) => axis switch
    {
        JoyAxis.LeftX or JoyAxis.LeftY => PadGlyph.LeftStick,
        JoyAxis.RightX or JoyAxis.RightY => PadGlyph.RightStick,
        JoyAxis.TriggerLeft => PadGlyph.Lt,
        JoyAxis.TriggerRight => PadGlyph.Rt,
        _ => null,
    };

    /// <summary>The Xbox picture, or the one at the same place on the controller in use.</summary>
    private static PadGlyph ForFamily(PadGlyph xbox) => (InputDevice.Family, xbox) switch
    {
        (PadFamily.PlayStation, PadGlyph.A) => PadGlyph.Cross,
        (PadFamily.PlayStation, PadGlyph.B) => PadGlyph.Circle,
        (PadFamily.PlayStation, PadGlyph.X) => PadGlyph.Square,
        (PadFamily.PlayStation, PadGlyph.Y) => PadGlyph.Triangle,
        (PadFamily.PlayStation, PadGlyph.Lb) => PadGlyph.L1,
        (PadFamily.PlayStation, PadGlyph.Rb) => PadGlyph.R1,
        (PadFamily.PlayStation, PadGlyph.Lt) => PadGlyph.L2,
        (PadFamily.PlayStation, PadGlyph.Rt) => PadGlyph.R2,
        (PadFamily.PlayStation, PadGlyph.Menu) => PadGlyph.Options,
        (PadFamily.PlayStation, PadGlyph.View) => PadGlyph.Create,
        (PadFamily.Nintendo, PadGlyph.A) => PadGlyph.B,
        (PadFamily.Nintendo, PadGlyph.B) => PadGlyph.A,
        (PadFamily.Nintendo, PadGlyph.X) => PadGlyph.Y,
        (PadFamily.Nintendo, PadGlyph.Y) => PadGlyph.X,
        (PadFamily.Nintendo, PadGlyph.Lb) => PadGlyph.L,
        (PadFamily.Nintendo, PadGlyph.Rb) => PadGlyph.R,
        (PadFamily.Nintendo, PadGlyph.Lt) => PadGlyph.Zl,
        (PadFamily.Nintendo, PadGlyph.Rt) => PadGlyph.Zr,
        (PadFamily.Nintendo, PadGlyph.Menu) => PadGlyph.Plus,
        (PadFamily.Nintendo, PadGlyph.View) => PadGlyph.Minus,
        _ => xbox,
    };
}
