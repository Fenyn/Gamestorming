using System;
using Godot;

namespace Ungilded.Fx;

/// <summary>Draws the branching lines of cracks and of lightning burns, one texel for each pixel of the floor.
/// Red is the line, green is how far along the effect's reach it lies, blue is the lit lip beside a crack.</summary>
public static class MarkStrokes
{
    public const int CellsPerMetre = 26;

    public static ImageTexture Cracks(float reach, int arms, ulong seed)
    {
        int size = Mathf.CeilToInt(reach * 2 * CellsPerMetre) + 4;
        var image = Image.CreateEmpty(size, size, false, Image.Format.Rgb8);
        var random = new RandomNumberGenerator { Seed = seed };
        var centre = Vector2.One * size * 0.5f;
        float far = reach * CellsPerMetre;
        // Long cracks are straighter and thinner, or they look like roots.
        float wide = Mathf.Clamp(2.5f / reach, 0.6f, 1);
        for (int arm = 0; arm < arms; arm++)
        {
            float angle = Mathf.Tau * (arm + random.RandfRange(-0.3f, 0.3f)) / arms;
            Walk(image, random, centre + Vector2.Right.Rotated(angle) * far * 0.12f, angle, far * random.RandfRange(0.75f, 0.98f), 4.2f * wide, 3,
                point => point.DistanceTo(centre) / far, 0.34f * wide, 0.05f);
        }
        // Broken rings tie the arms together, as a floor hit from above breaks.
        for (int ring = 0; ring < 7; ring++)
        {
            float radius = far * random.RandfRange(0.25f, 0.72f), start = random.RandfRange(0, Mathf.Tau), length = random.RandfRange(0.5f, 1.1f);
            var last = centre + Vector2.Right.Rotated(start) * radius;
            for (int step = 1; step <= 7; step++)
            {
                var next = centre + Vector2.Right.Rotated(start + length * step / 7f) * radius * random.RandfRange(0.93f, 1.07f);
                Stroke(image, last, next, 1.9f, point => point.DistanceTo(centre) / far);
                last = next;
            }
        }
        Lip(image);
        return ImageTexture.CreateFromImage(image);
    }

    /// <summary>Thin forked burns that leave the middle on all sides.</summary>
    public static ImageTexture Forks(float reach, int arms, ulong seed)
    {
        int size = Mathf.CeilToInt(reach * 2 * CellsPerMetre) + 4;
        var image = Image.CreateEmpty(size, size, false, Image.Format.Rgb8);
        var random = new RandomNumberGenerator { Seed = seed };
        var centre = Vector2.One * size * 0.5f;
        float far = reach * CellsPerMetre;
        for (int arm = 0; arm < arms; arm++)
        {
            float angle = Mathf.Tau * (arm + random.RandfRange(-0.35f, 0.35f)) / arms;
            Walk(image, random, centre, angle, far * random.RandfRange(0.6f, 0.96f), 2.2f, 2, point => point.DistanceTo(centre) / far, 0.5f, 0.02f);
        }
        return ImageTexture.CreateFromImage(image);
    }

    /// <summary>The burn runs along the image's height, from its lower edge at 0.</summary>
    public static ImageTexture Burn(float length, float width, ulong seed)
    {
        int across = Mathf.CeilToInt(width * CellsPerMetre), along = Mathf.CeilToInt(length * CellsPerMetre);
        var image = Image.CreateEmpty(across, along, false, Image.Format.Rgb8);
        var random = new RandomNumberGenerator { Seed = seed };
        Func<Vector2, float> far = point => point.Y / along;
        for (int strand = 0; strand < 2; strand++)
        {
            var at = new Vector2(across * 0.5f, 0);
            float sway = 0;
            while (at.Y < along)
            {
                sway = sway * 0.7f + random.RandfRange(-7f, 7f);
                var next = new Vector2(Mathf.Clamp(across * 0.5f + sway + (strand * 2 - 1) * 2, 4, across - 4), at.Y + random.RandfRange(7, 15));
                Stroke(image, at, next, strand == 0 ? 2f : 1.1f, far);
                if (random.Randf() < 0.62f)
                {
                    float side = random.Randf() < 0.5f ? -1 : 1;
                    Walk(image, random, next, Mathf.Pi / 2 - side * random.RandfRange(0.5f, 1.05f), random.RandfRange(12, across * 0.5f), 1.5f, 2, far, 0.42f, 0.16f);
                }
                at = next;
            }
        }
        return ImageTexture.CreateFromImage(image);
    }

    private static void Walk(Image image, RandomNumberGenerator random, Vector2 at, float angle, float length, float wide, int forks,
        Func<Vector2, float> far, float bend, float forkShare)
    {
        float gone = 0;
        while (gone < length)
        {
            float step = random.RandfRange(4, 10);
            angle += random.RandfRange(-bend, bend);
            var next = at + Vector2.Right.Rotated(angle) * step;
            Stroke(image, at, next, Mathf.Lerp(wide, 0.8f, gone / length), far);
            if (forks > 0 && random.Randf() < forkShare + 0.12f)
                Walk(image, random, next, angle + (random.Randf() < 0.5f ? -1 : 1) * random.RandfRange(0.4f, 0.95f), (length - gone) * random.RandfRange(0.3f, 0.6f),
                    wide * 0.6f, forks - 1, far, bend, forkShare);
            at = next;
            gone += step;
        }
    }

    private static void Stroke(Image image, Vector2 from, Vector2 to, float wide, Func<Vector2, float> far)
    {
        int steps = Mathf.CeilToInt(from.DistanceTo(to) * 1.5f) + 1, reach = Mathf.CeilToInt(wide * 0.5f);
        for (int step = 0; step <= steps; step++)
        {
            var at = from.Lerp(to, step / (float)steps);
            for (int y = -reach; y <= reach; y++)
                for (int x = -reach; x <= reach; x++)
                {
                    var cell = new Vector2I(Mathf.FloorToInt(at.X) + x, Mathf.FloorToInt(at.Y) + y);
                    if (new Vector2(x, y).Length() > wide * 0.5f || cell.X < 0 || cell.Y < 0 || cell.X >= image.GetWidth() || cell.Y >= image.GetHeight()) continue;
                    float heavy = Mathf.Max(image.GetPixelv(cell).R, Mathf.Clamp(0.45f + wide * 0.2f, 0, 1));
                    image.SetPixelv(cell, new Color(heavy, Mathf.Clamp(far(at), 0, 1), 0));
                }
        }
    }

    /// <summary>The far side of a crack catches the light.</summary>
    private static void Lip(Image image)
    {
        using var lines = (Image)image.Duplicate();
        for (int y = 1; y < image.GetHeight(); y++)
            for (int x = 1; x < image.GetWidth(); x++)
                if (lines.GetPixel(x, y).R < 0.1f && lines.GetPixel(x - 1, y - 1) is { R: > 0.5f } crack)
                    image.SetPixel(x, y, new Color(0, crack.G, 1));
    }
}
