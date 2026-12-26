using System;
using PF2e.Grid;
using PF2e.MapGen;

namespace Ungilded.Terrain;

/// <summary>A map that joins the built one at a road, as it lies round the built map.</summary>
/// <param name="X">Column of its tile (0, 0) in the built map's tiles.</param>
/// <param name="Y">Row of its tile (0, 0) in the built map's tiles.</param>
/// <param name="Mouth">The built map's exit tile.</param>
/// <param name="Out">The step from the exit tile off the map.</param>
/// <param name="Lift">Corner units that bring its road level with the built map's.</param>
public readonly record struct NeighbourMap(MapLayout Layout, int X, int Y, (int X, int Y) Mouth, (int X, int Y) Out, int Lift)
{
    /// <summary>Half the width of the gap in the woods at the map's edge, tiles, and how much it widens with each tile out.</summary>
    public const int GapTiles = 5;
    private const float GapSpread = 0.5f;

    /// <summary>Tiles from the exit off the map, and to either side of the road, of a tile of the built map.</summary>
    public (int Ahead, int Aside) From(int x, int y) =>
        ((x - Mouth.X) * Out.X + (y - Mouth.Y) * Out.Y, Math.Abs((x - Mouth.X) * Out.Y) + Math.Abs((y - Mouth.Y) * Out.X));

    /// <summary>True where the gap shows this map in place of the woods, in the built map's tiles.</summary>
    public bool Shows(int x, int y)
    {
        var (ahead, aside) = From(x, y);
        return ahead >= 1 && aside <= GapTiles + ahead * GapSpread
            && Layout.IsInBounds(x - X, y - Y) && Layout.GetTile(x - X, y - Y) != TileRole.Empty;
    }

    /// <summary>The neighbour whose exit tile is <paramref name="theirs"/>, lifted so the two exit tiles lie level.</summary>
    public static NeighbourMap Join(MapLayout board, (int X, int Y) mouth, (int X, int Y) step, MapLayout layout, (int X, int Y) theirs) =>
        new(layout, mouth.X - theirs.X, mouth.Y - theirs.Y, mouth, step,
            board.GetCornerHeights(mouth.X, mouth.Y).MinHeight - layout.GetCornerHeights(theirs.X, theirs.Y).MinHeight);
}
