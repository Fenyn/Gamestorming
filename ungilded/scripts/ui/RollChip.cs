using Godot;

namespace Ungilded.UI;

/// <summary>Draws the panel's modifier numbers: signed, in the bold pixel font, alone or in a small box.</summary>
public static class RollChip
{
    /// <summary>Sharp only at multiples of 9.</summary>
    private const int FontSize = 27;
    private const float DigitHeight = 21, HalfHeight = 18, Padding = 8, Border = 2, EdgeWidth = 3;

    public static string Signed(int value) => $"{(value < 0 ? "−" : "+")}{Mathf.Abs(value)}";

    public static float Width(Control on, string text) => TextWidth(on, text) + Padding * 2;

    /// <param name="edge">A dark edge round the digits, for a number on the open board.</param>
    public static void Number(Control on, string text, Vector2 center, Color color, Color edge = default)
        => Text(on, Bold(on), text, new Vector2(center.X - TextWidth(on, text) / 2, center.Y + DigitHeight / 2), FontSize, color, edge);

    /// <summary>Pixel text with a hard edge one of its own pixels wide. <paramref name="at"/> is the start of its baseline.</summary>
    public static void Text(Control on, Font font, string text, Vector2 at, int size, Color color, Color edge = default)
    {
        if (text.Length == 0 || color.A <= 0) return;
        at = at.Round();
        if (edge.A > 0)
        {
            int step = Mathf.Clamp(size / 9, 3, 5);
            for (int x = -step; x <= step; x += step)
                for (int y = -step; y <= step; y += step)
                    if (x != 0 || y != 0) on.DrawString(font, at + new Vector2(x, y), text, HorizontalAlignment.Left, -1, size, edge with { A = edge.A * color.A });
        }
        on.DrawString(font, at, text, HorizontalAlignment.Left, -1, size, color);
    }

    public static void Boxed(Control on, string text, Vector2 center, float alpha, Color edge = default)
    {
        float width = Width(on, text);
        var box = new Rect2((center - new Vector2(width / 2, HalfHeight)).Round(), Mathf.Round(width), HalfHeight * 2);
        if (edge.A > 0) on.DrawRect(box.Grow(EdgeWidth), edge with { A = edge.A * alpha });
        on.DrawRect(box, UiColors.TextDim with { A = alpha });
        on.DrawRect(box.Grow(-Border), UiColors.Surface with { A = alpha });
        Number(on, text, center, UiColors.Text with { A = alpha });
    }

    public static float TextWidth(Control on, string text) => Bold(on).GetStringSize(text, HorizontalAlignment.Left, -1, FontSize).X;

    private static Font Bold(Control on) => on.GetThemeFont("font", "CombatLogCaption");
}
