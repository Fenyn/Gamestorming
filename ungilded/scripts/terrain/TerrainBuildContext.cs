using Ungilded.Data;
using Godot;
using PF2e.Grid;
using PF2e.MapGen;

namespace Ungilded.Terrain;

/// <summary>
/// Everything one terrain build shares: the layout and theme it reads, the derived grids it computed
/// once, and the two sinks geometry goes into. <see cref="TerrainMeshBuilder.Build"/> makes one of
/// these and hands it to every pass, so no pass re-derives a grid another pass already has.
/// </summary>
internal sealed class TerrainBuildContext
{
    internal required MapLayout Layout { get; init; }

    internal required MapThemeDefinition Theme { get; init; }

    /// <summary>World Y per corner-height unit — <see cref="MapThemeDefinition.HeightScale"/>.</summary>
    internal required float HeightScale { get; init; }

    internal required int Width { get; init; }

    internal required int Height { get; init; }

    /// <summary>
    /// The one surface grid every surface decision reads: the ground texture bake, the top faces and
    /// the cliff faces. A bank-dirt shore then gets an earth lip and a grass-topped cover block a grass
    /// overhang, because nothing is looking at a second opinion.
    /// </summary>
    internal required SurfaceType[] EffectiveSurfaces { get; init; }

    internal required SurfacePalette Palette { get; init; }

    /// <summary>The single-surface collision buffer: tops, cliff walls and void floors.</summary>
    internal required MeshBuffer Collision { get; init; }

    /// <summary>Where the passes log the cliff faces they emit, for a spike. Null in a normal build.</summary>
    internal TerrainDebugFaces? Debug { get; init; }

    /// <summary>Tiles that get top-surface grid lines. Resolved from
    /// <see cref="TerrainMeshOptions.GridLineRect"/> to the whole layout when the caller named none,
    /// so the passes never carry a null case.</summary>
    internal required TileRect GridLines { get; init; }

    /// <summary>Per tile corner, (Width + 1) × (Height + 1) row by row: tiles from open floor
    /// (<see cref="WallMass"/>). Written as the vertex colour of wall tops, which the ground shader
    /// darkens by. Null when the theme darkens no mass.</summary>
    internal float[]? CornerMass { get; init; }

    /// <summary>Tiles in at which the darkening is full.</summary>
    internal float MassTiles { get; init; } = 1f;

    /// <summary>Tiles in past which wall tops fade to the void colour, and over how many tiles; a
    /// start of <see cref="float.PositiveInfinity"/> never fades.</summary>
    internal float MassVoidFrom { get; init; } = float.PositiveInfinity;
    internal float MassVoidSpan { get; init; } = 1f;

    /// <summary>Vertex colour for a wall top corner at corner (<paramref name="cx"/>, <paramref name="cy"/>):
    /// red 1 at the floor's edge falling to 0 at <see cref="MassTiles"/>, green 1 falling to 0 over
    /// the void fade.</summary>
    internal Color MassColor(int cx, int cy)
    {
        float depth = CornerMass![cy * (Width + 1) + cx];
        float mass = 1f - Mathf.Clamp(depth / Mathf.Max(MassTiles, 0.01f), 0f, 1f);
        float keep = 1f - Mathf.Clamp((depth - MassVoidFrom) / Mathf.Max(MassVoidSpan, 0.01f), 0f, 1f);
        return new Color(mass, keep, 1f, 1f);
    }

    /// <summary>A walkable field build (<see cref="TerrainMeshOptions.Field"/>).</summary>
    internal bool Field { get; init; }

    /// <summary><see cref="TerrainMeshOptions.SlopedShores"/>.</summary>
    internal bool SlopedShores { get; init; }

    /// <summary>True for a crossing over water on a field. The terrain draws no deck there, only the water
    /// under it: the dressing lays an iron grating the water shows through.</summary>
    internal bool IsOpenCrossing(int x, int y) => Field && SurfaceAt(x, y) != SurfaceType.Wood && LayoutQueries.IsWaterCrossing(Layout, x, y);

    /// <summary>Effective surface of one tile.</summary>
    internal SurfaceType SurfaceAt(int x, int y) => EffectiveSurfaces[y * Width + x];

    /// <summary>
    /// The four world corners of a tile top. Tile (x, y) occupies world x..x+1 on X and y..y+1 on Z
    /// (GridSpace convention): SW = (x, y), SE = (x+1, y), NW = (x, y+1), NE = (x+1, y+1).
    /// </summary>
    internal (Vector3 SW, Vector3 SE, Vector3 NE, Vector3 NW) CornerWorld(
        int x, int y, TileCornerHeights corners) =>
        (new Vector3(x, corners.SW * HeightScale, y),
         new Vector3(x + 1, corners.SE * HeightScale, y),
         new Vector3(x + 1, corners.NE * HeightScale, y + 1),
         new Vector3(x, corners.NW * HeightScale, y + 1));
}
