using System;
using System.Collections.Generic;
using Godot;
using PF2e.Grid;

namespace Ungilded.Terrain;

/// <summary>On a field the cut rock fades to the theme's void over the first tile from floor: the
/// stub caps, and the end faces of the rock left standing beside them. Battle boards do not fade.</summary>
public partial class TerrainCutaway
{
    /// <summary>The cap material carries the fade (<see cref="MapMaterials.CutawayCap"/>).</summary>
    private bool Fades => _capMaterial is ShaderMaterial cap && cap.GetShaderParameter(MapMaterials.FrontFadeUniform).AsBool();

    /// <summary>The wall material for the end faces, fading like the caps.</summary>
    private Material FadingWall(Material material) => Fades
        ? MapMaterials.FadingWall(material, ((ShaderMaterial)_capMaterial!).GetShaderParameter(MapMaterials.FrontVoidUniform).AsColor())
        : material;

    /// <summary>Which of a tile's eight neighbours are floor, in red, and whether it is a pillar, in green.</summary>
    private static Color FrontFlags(CutawayMap map, int x, int y)
    {
        int bits = 0;
        for (int i = 0; i < Around.Length; i++)
            if (map.IsFloor(x + Around[i].X, y + Around[i].Y)) bits |= 1 << i;
        return new Color(bits / 255f, map.IsPillar(x, y) ? 1f : 0f, 0f);
    }

    private static readonly (int X, int Y)[] Around = { (-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, -1), (-1, 1), (1, 1) };

    /// <summary>The wall tile each lit face continues (<see cref="RoomWallOf"/>), by the face's two ends as tile
    /// corners. The next face along the same wall starts lit there and fades over its own tile.</summary>
    private static Dictionary<(CardinalDirection Toward, Vector2I Corner), Vector2I> LitEnds(CutawayMap map)
    {
        var ends = new Dictionary<(CardinalDirection, Vector2I), Vector2I>();
        foreach (var seam in map.Seams)
        {
            if (RoomWallOf(map, seam) is not { } wall) continue;
            var (left, right, _, _) = LayoutQueries.GetEdgeWorldPositions(seam.X, seam.Y, seam.Toward, 0, 0, 0, 0, 1f);
            ends[(seam.Toward, CornerOf(left))] = wall;
            ends[(seam.Toward, CornerOf(right))] = wall;
        }
        return ends;
    }

    private static Vector2I CornerOf(Vector3 v) => new(Mathf.RoundToInt(v.X), Mathf.RoundToInt(v.Z));

    /// <summary>An end face for terrain_wall.gdshader. Red runs with the tiles from floor at each end. Green is
    /// the same but 0 at a lit end, and counts while the room wall the face continues stands. Blue is how many
    /// tiles along the face that wall is, from 128.</summary>
    private static void AddEndFace(MeshBuffer buffer, CutawayMap map, float[] depth,
        Dictionary<(CardinalDirection Toward, Vector2I Corner), Vector2I> lit, CutawayMap.Seam seam,
        Vector3 tl, Vector3 tr, Vector3 bl, Vector3 br)
    {
        bool litLeft = lit.TryGetValue((seam.Toward, CornerOf(tl)), out var left);
        bool litRight = lit.TryGetValue((seam.Toward, CornerOf(tr)), out var right);
        var wall = litLeft ? left : litRight ? right : new Vector2I(seam.X, seam.Y);
        int along = wall.X - seam.X + wall.Y - seam.Y;
        TerrainGeometry.AddFadingWallQuad(buffer, null, tl, tr, br, bl, At(tl, litLeft), At(tr, litRight));

        Color At(Vector3 v, bool isLit)
        {
            var corner = CornerOf(v);
            float far = Mathf.Min(1f, depth[corner.Y * (map.Width + 1) + corner.X]);
            return new Color(far, isLit ? 0f : far, (along + 128) / 255f);
        }
    }

    /// <summary>The nearest wall tile on floor that the face runs on into along the same line, where the face looks
    /// over one tile of rock at floor. Null where there is none: the face is loose rock.</summary>
    private static Vector2I? RoomWallOf(CutawayMap map, CutawayMap.Seam seam)
    {
        var (dx, dy) = seam.Toward switch
        {
            CardinalDirection.North => (0, 1),
            CardinalDirection.South => (0, -1),
            CardinalDirection.East => (1, 0),
            _ => (-1, 0),
        };
        for (int steps = 1; steps <= MaxRun; steps++)
            foreach (int side in new[] { -steps, steps })
            {
                int x = seam.X + side * Mathf.Abs(dy), y = seam.Y + side * Mathf.Abs(dx);
                if (!map.IsFloor(x, y) && map.IsFloor(x + dx, y + dy) && RunsTo(side)) return new Vector2I(x, y);
            }
        return null;

        bool RunsTo(int side)
        {
            for (int i = 0; i != side; i += Math.Sign(side))
            {
                int x = seam.X + i * Mathf.Abs(dy), y = seam.Y + i * Mathf.Abs(dx);
                if (map.IsFloor(x, y) || !map.IsFloor(x + 2 * dx, y + 2 * dy)) return false;
            }
            return true;
        }
    }

    /// <summary>Tiles along a wall a face looks for the room's wall. Blue holds up to 127.</summary>
    private const int MaxRun = 32;
}

public sealed partial class CutawayMap
{
    /// <summary>Tile (x, y) is open floor or water.</summary>
    public bool IsFloor(int x, int y) => Open(_layout, x, y);

    /// <summary>Tiles from floor at each tile corner.</summary>
    internal float[] FloorDepth() => WallMass.Corners(_layout);
}
