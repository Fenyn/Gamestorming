using System;

namespace Ungilded.Terrain;

/// <summary>The masonry a pick ray meets, as the cut draws it this frame.</summary>
public sealed partial class CutawayMap
{
    /// <summary>
    /// The first tile the cut can lower (<see cref="CanReveal"/>) whose drawn block a ray enters, and
    /// the distance along the ray, or null when it clears them all. A tile <paramref name="down"/>
    /// names is as high as its stub, or its foot where it drops away; any other keeps its full
    /// height. Positions are in layout space, as in <see cref="Blockers"/>.
    /// </summary>
    public (int X, int Y, float Distance)? FirstMasonry((float X, float Y, float Z) from, (float X, float Y, float Z) direction,
        float heightScale, Func<int, int, bool> down)
    {
        float enter = 0f, leave = float.PositiveInfinity;
        if (!Clip(from.X, direction.X, Width, ref enter, ref leave) || !Clip(from.Z, direction.Z, Height, ref enter, ref leave)) return null;
        int x = Math.Clamp((int)MathF.Floor(from.X + direction.X * enter), 0, Width - 1);
        int y = Math.Clamp((int)MathF.Floor(from.Z + direction.Z * enter), 0, Height - 1);
        int stepX = direction.X < 0f ? -1 : 1, stepY = direction.Z < 0f ? -1 : 1;
        while (x >= 0 && y >= 0 && x < Width && y < Height && enter <= leave)
        {
            float outX = direction.X == 0f ? float.PositiveInfinity : (x + (stepX > 0 ? 1 : 0) - from.X) / direction.X;
            float outY = direction.Z == 0f ? float.PositiveInfinity : (y + (stepY > 0 ? 1 : 0) - from.Z) / direction.Z;
            float exit = MathF.Min(outX, outY);
            if (CanReveal(x, y))
            {
                float top = (down(x, y) ? StubTop(x, y) : WallTop(x, y)) * heightScale;
                if (from.Y + direction.Y * enter <= top) return (x, y, enter);
                if (from.Y + direction.Y * exit <= top) return (x, y, (top - from.Y) / direction.Y);
            }
            if (float.IsPositiveInfinity(exit)) return null;
            enter = exit;
            if (outX <= outY) x += stepX;
            else y += stepY;
        }
        return null;
    }

    /// <summary>Narrow a ray's span to where it lies between 0 and <paramref name="size"/> on one axis.</summary>
    private static bool Clip(float from, float direction, int size, ref float enter, ref float leave)
    {
        if (direction == 0f) return from >= 0f && from < size;
        float a = -from / direction, b = (size - from) / direction;
        enter = MathF.Max(enter, MathF.Min(a, b));
        leave = MathF.Min(leave, MathF.Max(a, b));
        return enter < leave;
    }
}
