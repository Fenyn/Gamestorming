using System.Collections.Generic;
using Godot;

namespace Ungilded.Combat;

/// <summary>Where the body lies on one drawn picture, and the pixels of its outer and inner lines.</summary>
internal sealed class StudyPage
{
    private static readonly Dictionary<(Rid Page, int Cell), StudyPage> Known = new();
    private const int MostKept = 96;

    public Rect2I Body { get; private init; }
    public IReadOnlyList<Vector2I> Lines { get; private init; } = System.Array.Empty<Vector2I>();

    public static StudyPage? Read(Texture2D page, int columns, int rows, int cell, float toneStep)
    {
        var key = (page.GetRid(), cell);
        if (Known.TryGetValue(key, out var known)) return known;
        using var whole = page.GetImage();
        if (whole == null) return null;
        if (whole.IsCompressed()) whole.Decompress();
        whole.Convert(Image.Format.Rgba8);
        int width = whole.GetWidth() / columns, height = whole.GetHeight() / rows;
        var from = new Vector2I(cell % columns * width, cell / columns * height);
        var bytes = whole.GetData();
        int stride = whole.GetWidth() * 4;
        int At(int x, int y) => (from.Y + y) * stride + (from.X + x) * 4;
        bool Solid(int x, int y) => x >= 0 && y >= 0 && x < width && y < height && bytes[At(x, y) + 3] > 127;
        float Tone(int x, int y)
        {
            int i = At(x, y);
            return (bytes[i] * 0.299f + bytes[i + 1] * 0.587f + bytes[i + 2] * 0.114f) / 255f;
        }
        var lines = new List<Vector2I>();
        Vector2I low = new(width, height), high = new(-1, -1);
        for (int y = 0; y < height; y++)
            for (int x = 0; x < width; x++)
            {
                if (!Solid(x, y)) continue;
                (low, high) = (low.Min(new Vector2I(x, y)), high.Max(new Vector2I(x, y)));
                bool right = Solid(x + 1, y), below = Solid(x, y + 1);
                if (!right || !below || !Solid(x - 1, y) || !Solid(x, y - 1)
                    || Tone(x, y) - Tone(x + 1, y) > toneStep || Tone(x, y) - Tone(x, y + 1) > toneStep) lines.Add(new(x, y));
            }
        if (high.X < 0) return null;
        if (Known.Count >= MostKept) Known.Clear();
        return Known[key] = new StudyPage { Body = new Rect2I(low, high - low + Vector2I.One), Lines = lines };
    }
}
