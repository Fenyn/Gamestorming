using Godot;

namespace Ungilded.UI;

/// <summary>Draws the panel's modifier numbers: signed, in the bold pixel font, alone or in a small box.</summary>
public static class RollChip
{
    /// <summary>Sharp only at multiples of 9.</summary>
    private const int FontSize = 27;
    private const float DigitHeight = 21, HalfHeight = 18, Padding = 8, Border = 2;

    public static string Signed(int value) => $"{(value < 0 ? "−" : "+")}{Mathf.Abs(value)}";

    public static float Width(Control on, string text) => TextWidth(on, text) + Padding * 2;

    public static void Number(Control on, string text, Vector2 center, Color color)
        => on.DrawString(Bold(on), new Vector2(center.X - TextWidth(on, text) / 2, center.Y + DigitHeight / 2).Round(), text,
            HorizontalAlignment.Left, -1, FontSize, color);

    public static void Boxed(Control on, string text, Vector2 center, float alpha)
    {
        float width = Width(on, text);
        var box = new Rect2((center - new Vector2(width / 2, HalfHeight)).Round(), Mathf.Round(width), HalfHeight * 2);
        on.DrawRect(box, UiColors.TextDim with { A = alpha });
        on.DrawRect(box.Grow(-Border), UiColors.Surface with { A = alpha });
        Number(on, text, center, UiColors.Text with { A = alpha });
    }

    private static float TextWidth(Control on, string text) => Bold(on).GetStringSize(text, HorizontalAlignment.Left, -1, FontSize).X;

    private static Font Bold(Control on) => on.GetThemeFont("font", "CombatLogCaption");
}
