using Godot;

namespace Ungilded.UI;

/// <summary>The names on the large maps: a label in a style of the theme with an ink outline.</summary>
public static class MapLabels
{
    public static Label Make(string text, StringName style, int outline, Color color = default)
    {
        var label = new Label
        {
            Text = text,
            ThemeTypeVariation = style,
            HorizontalAlignment = HorizontalAlignment.Center,
            MouseFilter = Control.MouseFilterEnum.Ignore,
        };
        label.AddThemeConstantOverride("outline_size", outline);
        label.AddThemeColorOverride("font_outline_color", UiColors.Ink);
        if (color.A > 0f) label.AddThemeColorOverride("font_color", color);
        return label;
    }
}
