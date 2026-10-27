using Godot;

namespace Ungilded.Freeplay;

/// <summary>Unavailable rows remain inspectable without using the available button styles.</summary>
public static class BrowseRowStyle
{
    public static void Apply(Button row, bool unavailable)
    {
        foreach (var style in new[] { "normal", "hover", "pressed", "hover_pressed" })
        {
            if (unavailable) row.AddThemeStyleboxOverride(style, row.GetThemeStylebox("disabled"));
            else row.RemoveThemeStyleboxOverride(style);
        }
    }

    public static Color TextColor(Button row, bool unavailable) => row.GetThemeColor(unavailable
        ? "font_disabled_color" : row.ButtonPressed ? "font_pressed_color" : "font_color");
}
