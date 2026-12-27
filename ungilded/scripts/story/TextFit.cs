using System;
using Godot;

namespace Ungilded.Story;

/// <summary>Measures text for a panel that is as large as its words.</summary>
public static class TextFit
{
    public static float Width(Font font, string text, int size) =>
        font.GetMultilineStringSize(text, HorizontalAlignment.Left, -1, size).X;

    public static int Rows(Font font, string text, float width, int size) =>
        Math.Max(1, Mathf.RoundToInt(font.GetMultilineStringSize(text, HorizontalAlignment.Left, width, size).Y / font.GetHeight(size)));

    /// <summary>The narrowest width, down to half of <paramref name="width"/>, at which the text stays as high: its rows are then of like length.</summary>
    public static float Narrowest(float width, Func<float, float> height)
    {
        float full = height(width), step = width * 0.02f, least = width * 0.5f;
        while (width - step > least && height(width - step) <= full) width -= step;
        return width;
    }
}
