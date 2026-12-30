using System.Collections.Generic;
using PF2e.Grid;
using PF2e.MapGen;

namespace Ungilded.Terrain;

/// <summary>
/// Turns a tree-biome layout's Wall tiles from raised terrain blocks into TREE SPOTS: each tile is
/// flattened to the ground elevation it stands on and its position is returned, so the stage can
/// stand a billboard tree prop there instead of the crate-shaped block the mesh builder would draw.
///
/// This runs on the RENDER layout only (the skirted copy), never on the board the rules engine
/// reads — the original tile keeps its Wall role, so it still blocks movement and sight exactly as
/// before; only what the eye sees changes. Enclosed biomes (vault walls that really are walls)
/// never call this: the gate is <see cref="BackdropThemeDefinition.WallsAreTrees"/>.
/// </summary>
public static class TreeWalls
{
    private const int Units = TileCornerHeights.UnitsPerElevation;

    /// <summary>Corner units the water of a walked field lies under the surface drawn for it, which keeps the party out.</summary>
    public const int FieldWaterSinkUnits = 9;

    private const int BankSalt = 0x3B1D;

    /// <summary>Flatten every Wall tile of <paramref name="layout"/> to its ground elevation and
    /// return the flattened positions, in the layout's own tile coordinates.</summary>
    /// <param name="field">The board of a walked field inside <paramref name="layout"/>, or null for a battle board. In
    /// it a wall keeps the slope of the ground it stands on, which lies <paramref name="wallHeight"/> under its top, and a
    /// wall that holds an object is that object on open ground, with no tree. Water rises to its drawn surface.</param>
    /// <param name="board">The board inside <paramref name="layout"/>, with the halo round it.</param>
    /// <param name="closed">The ground of a closed exit, or null for the room's own.</param>
    public static List<(int X, int Y)> Convert(MapLayout layout, TileRect board, TileRect? field = null, int wallHeight = 0, SurfaceType? closed = null)
    {
        var spots = new List<(int X, int Y)>();

        for (int y = 0; y < layout.Height; y++)
        {
            for (int x = 0; x < layout.Width; x++)
            {
                if (layout.GetTile(x, y) == TileRole.Water && field?.Contains(x, y) == true)
                    layout.SetCornerHeights(x, y, TileCornerHeights.Flat(layout.GetCornerHeights(x, y).MaxHeight + FieldWaterSinkUnits));
                if (layout.GetTile(x, y) != TileRole.Wall) continue;

                if (field?.Contains(x, y) == true)
                {
                    var top = layout.GetCornerHeights(x, y);
                    layout.SetCornerHeights(x, y, new TileCornerHeights { NW = top.NW - wallHeight, NE = top.NE - wallHeight, SE = top.SE - wallHeight, SW = top.SW - wallHeight });
                    if (layout.Holds(x, y, SquareFeature.Object)) layout.SetTile(x, y, TileRole.Ground);
                    else spots.Add((x, y));
                    continue;
                }

                // A closed exit is open ground that the props of ClosedExits fill.
                if (layout.Holds(x, y, SquareFeature.ClosedExit))
                {
                    layout.SetCornerHeights(x, y, TileCornerHeights.Flat(layout.GetCornerHeights(x, y).MinHeight - wallHeight));
                    if (closed is { } ground && !layout.Holds(x, y, SquareFeature.SecretDoor)) layout.SetSurface(x, y, ground);
                    continue;
                }

                // A wall of an authored room with no tree in it is a bank of bare rock.
                if (layout.RoomId != null && !layout.Holds(x, y, SquareFeature.Tree))
                {
                    layout.SetCornerHeights(x, y, TileCornerHeights.Flat(layout.GetCornerHeights(x, y).MinHeight - wallHeight + RoomBackdrops.BankRise(layout.RoomId) * Units));
                    layout.SetSlope(x, y, SlopeType.Flat, 0);
                    continue;
                }

                // The halo rolls, so a tree there takes the slope of the ground round it.
                if (layout.RoomId == null && !board.Contains(x, y))
                {
                    int ground = layout.GetCornerHeights(x, y).MinHeight - wallHeight;
                    layout.SetCornerHeights(x, y, new TileCornerHeights { NW = Ground(x, y + 1, ground), NE = Ground(x + 1, y + 1, ground), SE = Ground(x + 1, y, ground), SW = Ground(x, y, ground) });
                    spots.Add((x, y));
                    continue;
                }

                // A halo wall's elevation is its top, so an authored room reads the ground from under it.
                layout.SetCornerHeights(x, y, TileCornerHeights.Flat(
                    layout.RoomId != null ? layout.GetCornerHeights(x, y).MinHeight - wallHeight : layout.GetElevation(x, y) * Units));
                layout.SetSlope(x, y, SlopeType.Flat, 0);
                spots.Add((x, y));
            }
        }

        if (field is { } rect) DeepenBanks(layout, rect);
        return spots;

        // The height of the open ground, or of the board's own trees, that meets at a corner. Corners name +Z as north.
        int Ground(int cx, int cy, int none)
        {
            int lowest = int.MaxValue;
            for (int y = cy - 1; y <= cy; y++)
                for (int x = cx - 1; x <= cx; x++)
                {
                    if (!layout.IsInBounds(x, y) || layout.GetTile(x, y) is TileRole.Water or TileRole.Empty) continue;
                    if (layout.GetTile(x, y) == TileRole.Wall)
                    {
                        if (board.Contains(x, y)) lowest = System.Math.Min(lowest, layout.GetElevation(x, y) * Units);
                        continue;
                    }
                    var at = layout.GetCornerHeights(x, y);
                    lowest = System.Math.Min(lowest, cy > y ? cx > x ? at.NE : at.NW : cx > x ? at.SE : at.SW);
                }
            return lowest == int.MaxValue ? none : lowest;
        }
    }

    /// <summary>Take each corner of the ground that touches water one or two units lower, by place, so the shoreline runs
    /// across the tile beside the water and bends.</summary>
    private static void DeepenBanks(MapLayout layout, TileRect field)
    {
        for (int y = field.Y; y < field.Y + field.Height; y++)
            for (int x = field.X; x < field.X + field.Width; x++)
            {
                if (layout.GetTile(x, y) is TileRole.Water or TileRole.Bridge or TileRole.Empty) continue;
                var at = layout.GetCornerHeights(x, y);
                // Corners name +Z as north.
                layout.SetCornerHeights(x, y, new TileCornerHeights { NW = at.NW - Extra(x, y + 1), NE = at.NE - Extra(x + 1, y + 1), SE = at.SE - Extra(x + 1, y), SW = at.SW - Extra(x, y) });
            }

        int Extra(int cx, int cy)
        {
            bool water = false;
            for (int y = cy - 1; y <= cy; y++)
                for (int x = cx - 1; x <= cx; x++)
                {
                    if (!field.Contains(x, y)) continue;
                    if (layout.GetTile(x, y) == TileRole.Bridge) return 0;
                    water |= layout.GetTile(x, y) == TileRole.Water;
                }
            return !water ? 0 : MapHash.Hash01(cx, cy, layout.Seed + BankSalt) < 0.5f ? 1 : 2;
        }
    }
}
