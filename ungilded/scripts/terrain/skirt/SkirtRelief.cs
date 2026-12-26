using System;

namespace Ungilded.Terrain;

/// <summary>The heights, in corner units, of the ground between pinned corners: an even slope from one to the next, with
/// swells on it and a rise toward the rim.</summary>
internal sealed class SkirtRelief
{
    private const int Sweeps = 160;
    private const float OverRelax = 1.85f;

    /// <summary>Corner units the rim stands above the land inside it, and the ring where the rise begins.</summary>
    private const float RiseUnits = 34f;
    private const int RiseFrom = 9;

    private const float SwellUnits = 4f, SwellTiles = 7f;

    /// <summary>Tiles from a pinned corner over which the rise and the swells come in.</summary>
    private const float Clearance = 9f;

    private const int SwellSalt = 0x3F19;
    private const float Free = float.MaxValue;

    private readonly int _w, _h;
    private readonly float[] _height;
    private readonly bool[] _pinned;

    internal SkirtRelief(int width, int height)
    {
        (_w, _h) = (width + 1, height + 1);
        _height = new float[_w * _h];
        _pinned = new bool[_w * _h];
        Array.Fill(_height, Free);
    }

    /// <summary>Hold a corner at <paramref name="units"/>, or at the lowest height asked for it.</summary>
    internal void Pin(int x, int y, float units)
    {
        int i = y * _w + x;
        _height[i] = Math.Min(_height[i], units);
        _pinned[i] = true;
    }

    /// <summary>Hold a corner at <paramref name="units"/> whatever was asked for it before.</summary>
    internal void Force(int x, int y, float units)
    {
        _height[y * _w + x] = units;
        _pinned[y * _w + x] = true;
    }

    internal int At(int x, int y) => (int)MathF.Round(_height[y * _w + x]);

    internal void Solve(Func<int, int, int> ring, int margin, int seed)
    {
        float sum = 0f;
        int pins = 0;
        for (int i = 0; i < _height.Length; i++)
            if (_pinned[i])
            {
                sum += _height[i];
                pins++;
            }
        for (int i = 0; i < _height.Length; i++)
            if (!_pinned[i]) _height[i] = pins > 0 ? sum / pins : 0f;
        for (int sweep = 0; sweep < Sweeps; sweep++)
            for (int y = 0; y < _h; y++)
                for (int x = 0; x < _w; x++)
                {
                    int i = y * _w + x;
                    if (_pinned[i]) continue;
                    float around = _height[y * _w + Math.Max(x - 1, 0)] + _height[y * _w + Math.Min(x + 1, _w - 1)]
                        + _height[Math.Max(y - 1, 0) * _w + x] + _height[Math.Min(y + 1, _h - 1) * _w + x];
                    _height[i] += (around * 0.25f - _height[i]) * OverRelax;
                }

        var far = Distances();
        for (int y = 0; y < _h; y++)
            for (int x = 0; x < _w; x++)
            {
                int i = y * _w + x;
                if (_pinned[i]) continue;
                float rise = RiseUnits * Smooth((ring(x, y) - RiseFrom) / (float)(margin - RiseFrom));
                float swell = SwellUnits * (Noise(x / SwellTiles, y / SwellTiles, seed + SwellSalt) * 2f - 1f);
                _height[i] += (rise + swell) * Smooth(far[i] / Clearance);
            }
    }

    /// <summary>Tiles from each corner to the nearest pinned one.</summary>
    private float[] Distances()
    {
        const float Diagonal = 1.4142f;
        var far = new float[_height.Length];
        for (int i = 0; i < far.Length; i++) far[i] = _pinned[i] ? 0f : 1e6f;
        for (int y = 0; y < _h; y++)
            for (int x = 0; x < _w; x++) Near(x, y, -1);
        for (int y = _h - 1; y >= 0; y--)
            for (int x = _w - 1; x >= 0; x--) Near(x, y, 1);
        return far;

        void Near(int x, int y, int way)
        {
            Take(x + way, y, 1f);
            Take(x, y + way, 1f);
            Take(x + way, y + way, Diagonal);
            Take(x - way, y + way, Diagonal);

            void Take(int nx, int ny, float step)
            {
                if (nx >= 0 && ny >= 0 && nx < _w && ny < _h) far[y * _w + x] = Math.Min(far[y * _w + x], far[ny * _w + nx] + step);
            }
        }
    }

    internal static float Smooth(float t)
    {
        t = Math.Clamp(t, 0f, 1f);
        return t * t * (3f - 2f * t);
    }

    /// <summary>Smooth noise, 0 to 1, one wave to a unit.</summary>
    internal static float Noise(float x, float y, int seed)
    {
        int ix = (int)MathF.Floor(x), iy = (int)MathF.Floor(y);
        float fx = Smooth(x - ix), fy = Smooth(y - iy);
        float near = Mix(MapHash.Hash01(ix, iy, seed), MapHash.Hash01(ix + 1, iy, seed), fx);
        return Mix(near, Mix(MapHash.Hash01(ix, iy + 1, seed), MapHash.Hash01(ix + 1, iy + 1, seed), fx), fy);
    }

    private static float Mix(float a, float b, float t) => a + (b - a) * t;
}
