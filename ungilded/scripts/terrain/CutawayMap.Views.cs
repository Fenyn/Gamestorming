using System;
using System.Collections.Generic;
using PF2e.MapGen;

namespace Ungilded.Terrain;

/// <summary>
/// The views of a <see cref="CutawayMap"/>: each camera quadrant splits into five slants, from looking
/// along z, across the diagonal, to looking along x. A field uses them for the masonry in front
/// of its floor. A wall hides floor only in the directions the camera can look in a view, so a cut
/// does not run along a wall past the floor it uncovers.
/// </summary>
public sealed partial class CutawayMap
{
    public const int Slants = 5;
    public const int Views = 4 * Slants;
    private const int AllSlants = (1 << Slants) - 1;

    /// <summary>Degrees off the z axis where each slant starts, and the last one ends. In the first and
    /// last the camera looks along the walls on one axis (<see cref="SideOn"/>).</summary>
    private static readonly float[] SlantEnds = { 0f, 12f, 22.5f, 67.5f, 78f, 90f };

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
    public static int Slant(float degrees) 
    {
        int slant = 0;
        while (slant < Slants - 1 && degrees >= SlantEnds[slant + 1]) slant++;
        return slant;
    }

    /// <summary>The camera of this slant looks along a wall that faces the x axis
    /// (<paramref name="facesX"/>) or the z axis: the wall hides almost nothing, so it stands.</summary>
    private static bool SideOn(int slant, bool facesX) => slant == (facesX ? 0 : Slants - 1);

    /// <summary>True when a sight line from the middle of some floor in view crosses wall tile (x, y)
    /// within <see cref="FrontDepth"/> tiles on its way to a camera of this view.
    /// A channel's mouth does not count, or it would notch the wall it runs through.</summary>
    private bool ReachesFloor(int x, int y, int sx, int sz, int slant)
    {
        int depth = FrontDepth(x, y);
        foreach (var (dx, dy) in depth > _maxFrontDepth ? StepsFor(depth)[slant] : _steps[slant])
        {
            int fx = x - dx * sx, fy = y - dy * sz;
            if (Math.Max(dx, dy) > _maxFrontDepth && !IsSunkFor(x, y, fx, fy)) continue;
            if (ShowsFloor(fx, fy) && !IsMouth(fx, fy)) return true;
        }
        return false;
    }

    /// <summary>True when wall tile (x, y), in a slant that looks along it, also stands across the end of
    /// floor straight behind it.</summary>
    private bool EndsView(int x, int y, int sx, int sz, int slant, int view)
    {
        int dx = slant == 0 ? 0 : sx, dy = slant == 0 ? sz : 0;
        if (!DownOrFloor(x - dx, y - dy, view)) return false;
        for (int i = 1; i <= _maxFrontDepth; i++)
            if (ShowsFloor(x - dx * i, y - dy * i) && !IsMouth(x - dx * i, y - dy * i)) return true;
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

    /// <summary>Cut the single tiles the cut leaves standing on their own: at least two sides cut, at
    /// most one side against a standing wall, and no open floor on the camera's side, where the tile
    /// would be a wall the player looks at.</summary>
    private void CutLeftovers()
    {
        var found = new List<int>();
        var none = new HashSet<(int X, int Y)>();
        for (int view = 0; view < Views; view++)
        {
            do
            {
                found.Clear();
                for (int y = 0; y < Height; y++)
                    for (int x = 0; x < Width; x++)
                        if (IsLeftover(x, y, view, none) && !SheltersBay(x, y, SideX(view), SideZ(view), -1)) found.Add(y * Width + x);
                foreach (int i in found) _masks[i] |= 1 << view;
            }
            while (found.Count > 0);
        }
    }

    /// <summary>Add to <paramref name="down"/>, the tiles reveals take down in <paramref name="view"/>,
    /// each single tile they would leave standing on its own
    /// and the rest of each wall they would take in part.</summary>
    public void AddLeftovers(HashSet<(int X, int Y)> down, int view)
    {
        if (!LimitedDepth || down.Count == 0) return;
        AddWholeRuns(down, view);
        var queue = new Queue<(int X, int Y)>(down);
        while (queue.Count > 0)
        {
            var (x, y) = queue.Dequeue();
            foreach (var (dx, dy) in Directions)
            {
                var side = (x + dx, y + dy);
                if (_layout.IsInBounds(x + dx, y + dy) && !down.Contains(side) && IsLeftover(x + dx, y + dy, view, down) && down.Add(side))
                    queue.Enqueue(side);
            }
        }
    }

    private static int SideX(int view) => (QuadrantOf(view) & 1) != 0 ? -1 : 1;
    private static int SideZ(int view) => (QuadrantOf(view) & 2) != 0 ? -1 : 1;

    private bool IsLeftover(int x, int y, int view, HashSet<(int X, int Y)> down)
    {
        int at = y * Width + x, slant = view % Slants;
        if (!_cuttable[at] || (_masks[at] >> view & 1) != 0 || Pinned(x, y, 1 << QuadrantOf(view))) return false;
        if ((slant < Slants - 1 && Open(_layout, x, y + SideZ(view))) || (slant > 0 && Open(_layout, x + SideX(view), y))) return false;
        int cut = 0, clear = 0;
        foreach (var (dx, dy) in Directions)
        {
            bool lowered = IsCutFrom(x + dx, y + dy, view) || down.Contains((x + dx, y + dy));
            if (lowered) cut++;
            if (lowered || (_layout.IsInBounds(x + dx, y + dy) && Open(_layout, x + dx, y + dy))) clear++;
        }
        return cut >= 2 && clear >= 3;
    }

    private static (int X, int Y)[][] StepsFor(int reach)
    {
        lock (HiddenSteps)
        {
            if (HiddenSteps.TryGetValue(reach, out var known)) return known;
            var steps = new (int X, int Y)[Slants][];
            for (int slant = 0; slant < Slants; slant++)
            {
                var tiles = new HashSet<(int X, int Y)>();
                float to = Math.Min(90f, SlantEnds[slant + 1] + SlantOverlap);
                for (float degrees = Math.Max(0f, SlantEnds[slant] - SlantOverlap); degrees <= to; degrees += RayDegrees)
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
