using System.Collections.Generic;
using PF2e.Grid;
using PF2e.MapGen;
using Ungilded.Terrain;

namespace Ungilded.World;

/// <summary>
/// What sets a field under the sky apart from the sewer: its walls are trees, its ground rolls and nothing outside the
/// party's room is dimmed. The biome decides (<see cref="BackdropThemeDefinition.WallsAreTrees"/>).
/// </summary>
public static class OpenAir
{
    /// <summary>The feature label of a tile thick with flowers.</summary>
    public const string FlowersLabel = "flowers";

    /// <summary>Corner units two tiles may differ by and still share one slope. A wider step stays a cliff.</summary>
    private const int SlopeUnits = 2 * ScreenPalette.CornerUnitsPerLevel;

    /// <summary>Corner units a stream's surface lies under the ground beside it.</summary>
    private const int StreamDropUnits = 1;

    /// <summary>Corner units the ground falls at a corner that touches water. A steeper bank holds the party fast: its foot
    /// square then spans more than a step. The drawn bank goes on down (<see cref="TreeWalls"/>).</summary>
    private const int BankUnits = 2;

    private const float RoadShare = 0.6f;

    public static bool Is(string? biome) => BackdropThemes.Get(biome).WallsAreTrees;

    /// <summary>Turn the painted height levels into slopes: each corner takes the mean floor of the tiles round it that
    /// are within <see cref="SlopeUnits"/> of its own. The deck of a bridge stays level and the ground beside it meets it.
    /// Elsewhere the ground falls to the water. The water lies <see cref="TreeWalls.FieldWaterSinkUnits"/> under the surface
    /// that is drawn, too deep a step for the party.</summary>
    public static void Soften(MapLayout layout, int wallHeight)
    {
        var floors = new int[layout.Width, layout.Height];
        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++)
            {
                floors[x, y] = Floor(layout, wallHeight, x, y);
                Surface(layout, x, y);
            }
        CloseRoads(layout);

        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++)
            {
                if (layout.GetTile(x, y) == TileRole.Water)
                    layout.SetCornerHeights(x, y, TileCornerHeights.Flat(floors[x, y] - StreamDropUnits - TreeWalls.FieldWaterSinkUnits));
                if (layout.GetTile(x, y) is TileRole.Water or TileRole.Bridge or TileRole.Empty) continue;
                int rise = layout.GetCornerHeights(x, y).MaxHeight - floors[x, y];
                int Corner(int dx, int dy) => rise + Shared(layout, floors, x, y, dx, dy);
                // Corners name +Z as north.
                layout.SetCornerHeights(x, y, new TileCornerHeights { NW = Corner(-1, 1), NE = Corner(1, 1), SE = Corner(1, -1), SW = Corner(-1, -1) });
            }
    }

    /// <summary>Grass grows under the trees, and a bridge is planks.</summary>
    private static void Surface(MapLayout layout, int x, int y)
    {
        var role = layout.GetTile(x, y);
        if (role == TileRole.Wall) layout.SetSurface(x, y, SurfaceType.Grass);
        else if (role == TileRole.Bridge) layout.SetSurface(x, y, SurfaceType.Wood);
    }

    /// <summary>A lettered tile of the picture is painted as plain floor. On a road or a pavement it takes that surface, as does any
    /// other notch with it on <see cref="RoadShare"/> of its sides.</summary>
    private static void CloseRoads(MapLayout layout)
    {
        var closed = new List<(int X, int Y, SurfaceType Road)>();
        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++)
            {
                if (layout.GetTile(x, y) != TileRole.Ground || layout.GetSurface(x, y) is SurfaceType.Dirt or SurfaceType.Stone) continue;
                int sides = 0, dirt = 0, stone = 0;
                for (int ny = y - 1; ny <= y + 1; ny++)
                    for (int nx = x - 1; nx <= x + 1; nx++)
                    {
                        if (nx == x && ny == y || !layout.IsInBounds(nx, ny)) continue;
                        sides++;
                        if (layout.GetSurface(nx, ny) == SurfaceType.Dirt) dirt++;
                        if (layout.GetSurface(nx, ny) == SurfaceType.Stone) stone++;
                    }
                if (dirt >= sides * RoadShare) closed.Add((x, y, SurfaceType.Dirt));
                else if (stone >= sides * RoadShare) closed.Add((x, y, SurfaceType.Stone));
            }
        foreach (var (x, y, road) in closed) layout.SetSurface(x, y, road);
    }

    private static int Floor(MapLayout layout, int wallHeight, int x, int y)
    {
        int top = layout.GetCornerHeights(x, y).MaxHeight;
        return layout.GetTile(x, y) switch
        {
            TileRole.Wall => top - wallHeight,
            TileRole.Cover => top - Content.SewerBoard.PillarHeightUnits,
            TileRole.Water => top + ScreenPalette.ChannelRecessUnits,
            _ => top,
        };
    }

    /// <summary>The height of the corner of tile (x, y) toward (dx, dy), which every tile in reach of it agrees on.</summary>
    private static int Shared(MapLayout layout, int[,] floors, int x, int y, int dx, int dy)
    {
        int own = floors[x, y];
        var near = new List<int>(4);
        bool shore = false;
        foreach (var (tx, ty) in new[] { (x, y), (x + dx, y), (x, y + dy), (x + dx, y + dy) })
        {
            if (!layout.IsInBounds(tx, ty) || layout.GetTile(tx, ty) == TileRole.Empty) continue;
            if (layout.GetTile(tx, ty) == TileRole.Water)
            {
                shore = true;
                continue;
            }
            int floor = floors[tx, ty];
            if (System.Math.Abs(floor - own) > SlopeUnits) continue;
            if (layout.GetTile(tx, ty) == TileRole.Bridge) return floor;
            near.Add(floor);
        }
        int sum = 0;
        foreach (int floor in near) sum += floor;
        int level = (int)System.Math.Round(sum / (double)near.Count, System.MidpointRounding.AwayFromZero);
        return shore ? level - BankUnits : level;
    }
}
