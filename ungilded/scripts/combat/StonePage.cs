using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Combat;

/// <summary>Turns one frame of a body into grey stone with cracks. Each colour becomes one of six greys by its lightness
/// among the body's own colours, so the shapes stay readable.</summary>
public static class StonePage
{
    private static readonly Color[] Tones = [new("2d2b2e"), new("474548"), new("636063"), new("827f7d"), new("a19d97"), new("c1bdb3")];
    private static readonly Color CrackTone = new("1d1b1f");
    private const float LipLift = 22 / 255f, LipMax = 224 / 255f;
    private const float Contrast = 0.7f, EndShare = 0.03f;

    /// <summary>The crack lines in pixels from the feet: x to the right of the body's middle, y up.</summary>
    private static readonly (int X, int Y)[] Cracks =
    [
        (-4, 35), (-4, 34), (-3, 33), (-2, 32), (3, 32), (-2, 31), (2, 31), (-2, 30), (2, 30), (-2, 29), (1, 29), (-1, 28), (1, 28),
        (1, 27), (1, 26), (1, 25), (0, 24), (1, 24), (0, 23), (1, 23), (0, 22), (1, 22), (0, 21), (1, 21), (-1, 20), (1, 20), (-2, 19),
        (-3, 18), (-4, 17), (-2, 17), (12, 17), (-4, 16), (-1, 16), (0, 16), (12, 16), (-5, 15), (1, 15), (11, 15), (-6, 14), (2, 14),
        (11, 14), (-6, 13), (10, 13), (10, 12), (10, 11), (9, 10), (10, 9), (10, 8), (11, 8), (10, 7), (11, 7), (10, 6), (11, 5),
    ];

    /// <summary>The stone picture of a frame in RGBA8, or null for an empty one.</summary>
    public static Image? Of(Image frame)
    {
        var body = new List<(Vector2I At, Color Colour)>();
        for (int y = 0; y < frame.GetHeight(); y++)
            for (int x = 0; x < frame.GetWidth(); x++)
                if (frame.GetPixel(x, y) is { A: >= 0.5f } colour) body.Add((new Vector2I(x, y), colour with { A = 1 }));
        if (body.Count == 0) return null;

        float[] sorted = body.Select(p => Lightness(p.Colour)).Order().ToArray();
        float low = sorted[(int)((sorted.Length - 1) * EndShare)], high = sorted[(int)((sorted.Length - 1) * (1 - EndShare))];
        float range = Math.Max(high - low, 0.001f);
        var stone = Image.CreateEmpty(frame.GetWidth(), frame.GetHeight(), false, Image.Format.Rgba8);
        foreach (var (at, colour) in body)
            stone.SetPixelv(at, Tones[(int)(Mathf.Pow(Mathf.Clamp((Lightness(colour) - low) / range, 0, 0.999f), Contrast) * Tones.Length)]);

        var solid = body.Select(p => p.At).ToHashSet();
        int feet = body.Max(p => p.At.Y), middle = body.Select(p => p.At.X).Order().ElementAt(body.Count / 2);
        bool Inside(Vector2I at) => solid.Contains(at) && solid.Contains(at + Vector2I.Left) && solid.Contains(at + Vector2I.Right)
            && solid.Contains(at + Vector2I.Up) && solid.Contains(at + Vector2I.Down);
        var cracks = Cracks.Select(c => new Vector2I(middle + c.X, feet - c.Y)).Where(Inside).ToHashSet();
        foreach (var crack in cracks)
        {
            stone.SetPixelv(crack, CrackTone);
            var lip = crack + Vector2I.Right;
            if (cracks.Contains(lip) || !Inside(lip)) continue;
            var tone = stone.GetPixelv(lip);
            stone.SetPixelv(lip, new Color(Lift(tone.R), Lift(tone.G), Lift(tone.B)));
        }
        return stone;
    }

    private static float Lift(float value) => Math.Min(value + LipLift, LipMax);

    private static float Lightness(Color colour) => colour.R * 0.3f + colour.G * 0.59f + colour.B * 0.11f;
}
