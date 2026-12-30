using System;

namespace Ungilded.Data;

/// <summary>The lighting picture of a sprite frame that the game itself drew. The same steps and strengths as tools/art/sprite_normals.py, which
/// makes them for frames on disk.</summary>
public static class SpriteNormals
{
    private const int Bevel = 5;
    private const float Depth = 2f, LumaDepth = 1.5f;

    /// <param name="color">Red, green, blue and alpha bytes.</param>
    public static byte[] Page(byte[] color, int width, int height)
    {
        // One clear pixel all round, so no step has to look past the border.
        int w = width + 2, h = height + 2;
        var solid = new bool[w * h];
        var luma = new float[w * h];
        for (int y = 0; y < height; y++)
            for (int x = 0; x < width; x++)
            {
                int from = (y * width + x) * 4, to = (y + 1) * w + x + 1;
                solid[to] = color[from + 3] > 0;
                luma[to] = (color[from] * 0.299f + color[from + 1] * 0.587f + color[from + 2] * 0.114f) / 255f;
            }
        int limit = Math.Max(1, Math.Min(Bevel, Math.Min(width, height) / 4));
        var dome = EdgeDistance(solid, w, h, limit);
        for (int n = 0; n < dome.Length; n++) { float t = 1f - dome[n] / limit; dome[n] = 1f - t * t; }
        dome = Blur(dome, solid, w, h);
        luma = Blur(luma, solid, w, h);

        var page = new byte[width * height * 4];
        for (int y = 0; y < height; y++)
            for (int x = 0; x < width; x++)
            {
                int to = (y * width + x) * 4, at = (y + 1) * w + x + 1;
                (page[to], page[to + 1], page[to + 2], page[to + 3]) = (128, 128, 255, 0);
                if (!solid[at]) continue;
                float gx = 0, gy = 0;
                for (int dy = -1; dy <= 1; dy++)
                    for (int dx = -1; dx <= 1; dx++)
                    {
                        if (dx == 0 && dy == 0) continue;
                        int near = at + dy * w + dx;
                        // The bevel falls to zero at the edge. The luma has no slope there.
                        float rise = (solid[near] ? dome[near] : 0f) * Depth + (solid[near] ? luma[near] : luma[at]) * LumaDepth;
                        float weight = (dx == 0 || dy == 0 ? 2f : 1f) / 8f;
                        gx += dx * weight * rise;
                        gy += dy * weight * rise;
                    }
                float length = MathF.Sqrt(gx * gx + gy * gy + 1f);
                (page[to], page[to + 1], page[to + 2], page[to + 3]) = (Byte(-gx / length), Byte(gy / length), Byte(1f / length), 255);
            }
        return page;
    }

    private static byte Byte(float value) => (byte)Math.Clamp(MathF.Round((value * 0.5f + 0.5f) * 255f), 0f, 255f);

    /// <summary>Steps from each solid pixel to the nearest clear one, up to <paramref name="limit"/>. Every second step also counts the corners.</summary>
    private static float[] EdgeDistance(bool[] solid, int w, int h, int limit)
    {
        var distance = new float[solid.Length];
        var inside = (bool[])solid.Clone();
        for (int step = 1; step <= limit; step++)
        {
            var next = (bool[])inside.Clone();
            for (int at = w; at < inside.Length - w; at++)
            {
                if (!inside[at]) continue;
                distance[at] = step;
                bool stays = inside[at - 1] && inside[at + 1] && inside[at - w] && inside[at + w];
                if (step % 2 == 0) stays = stays && inside[at - w - 1] && inside[at - w + 1] && inside[at + w - 1] && inside[at + w + 1];
                next[at] = stays;
            }
            inside = next;
        }
        return distance;
    }

    private static float[] Blur(float[] values, bool[] solid, int w, int h)
    {
        var result = new float[values.Length];
        for (int at = w; at < values.Length - w; at++)
        {
            if (!solid[at]) continue;
            float total = 0, share = 0;
            for (int dy = -1; dy <= 1; dy++)
                for (int dx = -1; dx <= 1; dx++)
                {
                    int near = at + dy * w + dx;
                    if (!solid[near]) continue;
                    float weight = (dx == 0 ? 2f : 1f) * (dy == 0 ? 2f : 1f);
                    total += values[near] * weight;
                    share += weight;
                }
            result[at] = total / share;
        }
        return result;
    }
}
