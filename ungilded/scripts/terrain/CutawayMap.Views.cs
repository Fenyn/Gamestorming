using System;
using System.Collections.Generic;
using PF2e.MapGen;

namespace Ungilded.Terrain;

/// <summary>
/// The views of a <see cref="CutawayMap"/>: each camera quadrant splits into three slants, looking
/// mostly along z, across the diagonal, or mostly along x. A field uses them for the masonry in front
/// of its floor. A wall hides floor only in the directions the camera can look in a view, so a cut
/// does not run along a wall past the floor it uncovers.
/// </summary>
public sealed partial class CutawayMap
{
    public const int Slants = 3;
    public const int Views = 4 * Slants;
    private const int AllSlants = (1 << Slants) - 1;

    /// <summary>Degrees off the z axis where one slant gives way to the next.</summary>
    public const float FirstSlantEnd = 22.5f, SecondSlantEnd = 67.5f;

    /// <summary>Degrees past its ends a slant still serves, since the camera keeps its slant a little
    /// past the line (TerrainCutaway).</summary>
    public const float SlantOverlap = 5f;

    /// <summary>Degrees between the sight lines tested across a slant, and tiles between the points
    /// tested along one.</summary>
    private const float RayDegrees = 5f, RayStep = 0.1f;

    /// <summary>A straight run of at least this many tiles facing away from the camera is cut whole. A
    /// shorter one is the end of a wall, cut only where it hides floor.</summary>
    private const int LongFaceTiles = 3;

    /// <summary>Per slant and reach, the steps back from a wall tile to the floor tiles it can hide,
    /// for a camera on the +x, +z side.</summary>
    private static readonly Dictionary<int, (int X, int Y)[][]> HiddenSteps = new();

    public static int View(int quadrant, int slant) => quadrant * Slants + slant;

    public static int QuadrantOf(int view) => view / Slants;

    /// <summary>The slant of a camera <paramref name="degrees"/> off the z axis, 0 to 90.</summary>
    public static int Slant(float degrees) => degrees < FirstSlantEnd ? 0 : degrees < SecondSlantEnd ? 1 : 2;

    /// <summary>True when a sight line from the middle of some floor in view crosses wall tile (x, y)
    /// within <see cref="_maxFrontDepth"/> tiles on its way to a camera of this view.
    /// A channel's mouth does not count, or it would notch the wall it runs through.</summary>
    private bool ReachesFloor(int x, int y, int sx, int sz, int slant)
    {
        foreach (var (dx, dy) in _steps[slant])
        {
            int fx = x - dx * sx, fy = y - dy * sz;
            if (ShowsFloor(fx, fy) && !IsMouth(fx, fy)) return true;
        }
        return false;
    }

    /// <summary>True for a one-tile gap a channel runs through a wall by: water with masonry on two
    /// opposite sides.</summary>
    private bool IsMouth(int x, int y) => _layout.GetTile(x, y) == TileRole.Water
        && ((Wall(x - 1, y) && Wall(x + 1, y)) || (Wall(x, y - 1) && Wall(x, y + 1)));

    /// <summary>True when wall tile (x, y) is part of a straight run that faces away from the camera
    /// along (dx, dy).</summary>
    private bool LongFace(int x, int y, int dx, int dy)
    {
        int run = 1;
        foreach (int side in new[] { -1, 1 })
            for (int i = 1; i < LongFaceTiles; i++)
            {
                int nx = x + dy * side * i, ny = y + dx * side * i;
                if (!_layout.IsInBounds(nx, ny) || !_cuttable[ny * Width + nx] || !BoundsView(nx, ny)) break;
                run++;
            }
        return run >= LongFaceTiles;

        // The floor of a bay counts here: the wall runs on past it.
        bool BoundsView(int wx, int wy) => _layout.IsInBounds(wx - dx, wy - dy) && _shown[(wy - dy) * Width + wx - dx]
            && HidesFloor(_layout, _board, wx, wy, dx, dy);
    }

    private static (int X, int Y)[][] StepsFor(int reach)
    {
        lock (HiddenSteps)
        {
            if (HiddenSteps.TryGetValue(reach, out var known)) return known;
            var steps = new (int X, int Y)[Slants][];
            float[] ends = { 0f, FirstSlantEnd, SecondSlantEnd, 90f };
            for (int slant = 0; slant < Slants; slant++)
            {
                var tiles = new HashSet<(int X, int Y)>();
                float to = Math.Min(90f, ends[slant + 1] + SlantOverlap);
                for (float degrees = Math.Max(0f, ends[slant] - SlantOverlap); degrees <= to; degrees += RayDegrees)
                {
                    float angle = degrees * MathF.PI / 180f;
                    for (float t = 0f; t <= reach; t += RayStep)
                        tiles.Add(((int)MathF.Floor(0.5f + MathF.Sin(angle) * t), (int)MathF.Floor(0.5f + MathF.Cos(angle) * t)));
                }
                tiles.Remove((0, 0));
                steps[slant] = new (int X, int Y)[tiles.Count];
                tiles.CopyTo(steps[slant]);
            }
            return HiddenSteps[reach] = steps;
        }
    }
}
