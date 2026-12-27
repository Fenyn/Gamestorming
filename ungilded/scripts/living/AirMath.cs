using Godot;

namespace Ungilded.Living;

/// <summary>The draught and the candle gutters as assets/shaders/living/air.gdshaderinc has them, for lights and sprites. Change both together.</summary>
public static class AirMath
{
    /// <summary>How hard the draught blows at <paramref name="x"/>, 0 to 1.</summary>
    public static float Gust(float x, float t)
    {
        float w = t - x * 0.8f;
        return Mathf.SmoothStep(-0.5f, 2.5f, Mathf.Sin(w * 0.41f) + Mathf.Sin(w * 0.263f + 1.7f) + Mathf.Sin(w * 0.117f + 4.1f));
    }

    /// <summary>How far flame number <paramref name="id"/> has guttered, 0 to 1.</summary>
    public static float FlameGutter(int id, float t)
    {
        float every = 17f + id * 3.1f;
        float turns = t / every + id * 0.37f;
        float n = Mathf.Floor(turns);
        float start = 0.1f + 0.6f * Mathf.PosMod(n * 0.7548777f + id * 0.5698403f, 1f);
        float k = (turns - n - start) * every / 2.6f;
        if (k is <= 0f or >= 1f) return 0f;
        return Mathf.SmoothStep(0f, 0.18f, k) * Mathf.SmoothStep(1f, 0.45f, k) * (0.8f + 0.2f * Mathf.Sin(k * 21f));
    }
}
