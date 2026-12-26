using Godot;
using PF2e.Grid;
using PF2e.MapGen;

namespace Ungilded.Terrain;

/// <summary>Draws a tile that rises one way as a flight of steps. The steps lie under the slope the tile has for the rules and
/// the pick ray, so tokens and tile marks, which follow the slope, never sink into a step.</summary>
internal static class StepPass
{
    private const int Steps = 3;
    private const float LipWidth = 0.05f;

    /// <summary>False for a tile that is flat, rises toward a corner, or slopes alone beside a flight.</summary>
    internal static bool TryRender(TerrainBuildContext ctx, int x, int y, SurfaceType surface, Vector3 sw, Vector3 se, Vector3 ne, Vector3 nw)
    {
        bool alongZ = sw.Y == se.Y && nw.Y == ne.Y && sw.Y != nw.Y;
        bool alongX = sw.Y == nw.Y && se.Y == ne.Y && sw.Y != se.Y;
        if (!alongZ && !alongX || !GoesOn(ctx, x, y, alongZ, false) && !GoesOn(ctx, x, y, alongZ, true)) return false;

        // At(u, v): u across the flight, v along it from its south or west end.
        Vector3 At(float u, float v, float height) => alongZ ? new Vector3(x + u, height, y + v) : new Vector3(x + v, height, y + u);
        float first = sw.Y, last = ne.Y;
        bool up = last > first;
        float low = Mathf.Min(first, last), rise = Mathf.Abs(last - first) / Steps;
        var walls = ctx.Palette.Wall(surface);
        var lips = ctx.Palette.Overlay(FaceKind.EdgeStrip);
        TerrainGeometry.AddQuad(ctx.Collision, null, sw, se, ne, nw);

        for (int i = 0; i < Steps; i++)
        {
            // Step i counts from the bottom; near is its lower side.
            float near = up ? (float)i / Steps : 1f - (float)i / Steps, far = up ? (float)(i + 1) / Steps : 1f - (float)(i + 1) / Steps;
            float height = low + i * rise, a = Mathf.Min(near, far), b = Mathf.Max(near, far);
            Vector3 tSW = At(0f, a, height), tNE = At(1f, b, height);
            Vector3 tSE = alongZ ? At(1f, a, height) : At(0f, b, height), tNW = alongZ ? At(0f, b, height) : At(1f, a, height);
            TerrainGeometry.AddQuad(ctx.Palette.Top(surface), null, tSW, tSE, tNE, tNW);

            // Seen from the foot of the flight, left is the high end across it for a flight north or west.
            bool leftIsFar = alongZ == up;
            Vector3 left = At(leftIsFar ? 1f : 0f, far, height), right = At(leftIsFar ? 0f : 1f, far, height);
            var lift = new Vector3(0f, rise, 0f);
            TerrainGeometry.AddWallQuad(walls, null, left + lift, right + lift, right, left);

            float lip = Mathf.Lerp(near, far, LipWidth * Steps);
            if (i > 0) TerrainGeometry.AddLiftedStrip(lips, At(leftIsFar ? 1f : 0f, near, height), At(leftIsFar ? 0f : 1f, near, height),
                At(leftIsFar ? 1f : 0f, lip, height), At(leftIsFar ? 0f : 1f, lip, height), 0.005f);

            // The sides, up to the slope, where no step of the next tile goes on from this one.
            foreach (bool side in new[] { false, true })
            {
                if (GoesOn(ctx, x, y, alongZ, side)) continue;
                float u = side ? 1f : 0f;
                Vector3 low0 = At(u, near, height), low1 = At(u, far, height), top1 = low1 + lift;
                // Facing into the flight: the west side of a flight along z faces east, the south side of one along x faces north.
                bool nearIsLeft = up == (alongZ == side);
                if (nearIsLeft) TerrainGeometry.AddWallQuad(walls, null, low0, top1, low1, low0);
                else TerrainGeometry.AddWallQuad(walls, null, top1, low0, low0, low1);
            }
        }
        return true;
    }

    /// <summary>The tile beside this one across the flight has the same slope.</summary>
    private static bool GoesOn(TerrainBuildContext ctx, int x, int y, bool alongZ, bool side)
    {
        int step = side ? 1 : -1, nx = alongZ ? x + step : x, ny = alongZ ? y : y + step;
        if (!ctx.Layout.IsInBounds(nx, ny) || ctx.Layout.GetTile(nx, ny) != TileRole.Ground) return false;
        TileCornerHeights own = ctx.Layout.GetCornerHeights(x, y), next = ctx.Layout.GetCornerHeights(nx, ny);
        return own.SW == next.SW && own.SE == next.SE && own.NE == next.NE && own.NW == next.NW;
    }
}
