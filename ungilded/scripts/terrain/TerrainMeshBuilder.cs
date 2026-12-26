using System;
using System.Collections.Generic;
using Ungilded.Data;
using Godot;
using PF2e.Grid;
using PF2e.MapGen;

namespace Ungilded.Terrain;

/// <summary>
/// Turns a generated <see cref="MapLayout"/> into the two meshes a battle map needs: a multi-surface
/// visual <see cref="ArrayMesh"/> with its materials baked on, and the collision triangles for the
/// trimesh picker. Static and pure — no scene, no state, no RNG. <see cref="Shape"/> does the vertex
/// work on any thread; <see cref="AddSurfaces"/> makes the engine's mesh of it on the main thread.
///
/// This class owns the tile loop only. It builds one <see cref="TerrainBuildContext"/> and calls the
/// per-feature passes (<see cref="GroundPass"/>, <see cref="BridgePass"/>, <see cref="WaterPass"/>,
/// <see cref="CliffPass"/>) in a fixed order, because the palette assigns surface indices in
/// first-touch order. Vertex maths lives in <see cref="TerrainGeometry"/>, layout reads in
/// <see cref="LayoutQueries"/>.
///
/// Ported from the Unity Tactics <c>TileMeshBuilder</c>, with five deliberate differences:
///
/// 1. <b>Winding is flipped on every triangle.</b> A triangle (a, b, c) is front-facing in Unity when
///    <c>Cross(b-a, c-a)</c> points at the viewer, and in Godot when it points AWAY (Godot's
///    right-handed space inverts the relationship). Emitting the Unity vertex order with the 2nd and
///    3rd indices swapped keeps the same face pointing outward. The explicit normal math ports
///    unchanged, so a triangle's stored normal and its geometric front normal agree.
/// 2. <b>Down-facing faces get down-facing normals.</b> Unity's <c>AddQuad</c> always flipped its normal
///    upward, so bridge undersides and pillar bottom caps shipped with normals pointing into the slab.
///    Here <c>faceDown</c> negates the normal along with the winding: the stored normal keeps agreeing
///    with the geometry, and an underside is lit like an underside — ambient, not sunlit.
/// 3. <b>No map centering.</b> Unity offset the grid by -w/2; here tile (0,0)'s corner sits on the
///    world origin, matching <c>GridSpace</c> (1 tile = 1 m, grid Y → world Z).
/// 4. <b>Empty-surface compaction.</b> Unity emitted empty submeshes to keep material indices aligned;
///    Godot rejects a surface with no vertices. Empty buffers are skipped and the baked materials
///    follow the surviving surface order.
/// 5. <b>CornerHeights is the only geometry source.</b> Never re-derive from SlopeType: bank sloping
///    mutates corners after slope assignment, so a water tile can carry incline geometry while still
///    recording SlopeType.Flat.
///
/// Two Unity paths are skipped for good: <c>BuildWallTileMesh</c>/<c>AddWallCapFace</c> (per-wall-tile
/// occlusion meshes; Unity's own occlusion controller was disabled) and the material variant pickers.
/// Unity's <c>DrawShallowSkirt</c> is also not ported: its call sites are commented out in the source
/// (a bank-side skirt z-fights the bank wall, which already extends <see cref="WaterWallDepth"/> below
/// the surface for exactly that reason), so porting it would be porting dead code.
/// </summary>
public static class TerrainMeshBuilder
{
    /// <summary>
    /// Absolute corner height of the canyon floor rendered under Empty tiles. Void cliff walls drop to
    /// it and each void tile gets a floor quad at it. -40 corner units = 10 elevations = ~50 ft below
    /// ground, which is a reliably lethal fall in PF2e.
    /// </summary>
    public const int VoidFloorCornerHeight = -40;

    /// <summary>terrain_ground.gdshader uniform: how far wall tops darken by their vertex colour.</summary>
    private const string MassDarkenUniform = "mass_darken";

    /// <summary>terrain_ground.gdshader uniform: the colour deep wall tops fade to.</summary>
    private const string MassVoidUniform = "mass_void";

    /// <summary>
    /// Extra depth (corner units) walls extend below the surface of a water or over-water bridge
    /// neighbour, so wave displacement reveals wall instead of sky. Must exceed the water shader's
    /// wave amplitude (0.5 world units here against the shader's 0.12).
    /// </summary>
    public const int WaterWallDepth = 4;

    /// <summary>Bridge slab thickness in corner units. 2 units x 0.125 HeightScale = 0.25 m of deck.</summary>
    public const int BridgeSlabThickness = 2;

    /// <summary>
    /// Depth of the blue water band shown at a map-edge water cross-section before it gives way to
    /// stone bedrock. 6 corner units = 1.5 elevations = ~7.5 ft of visible water.
    /// </summary>
    public const int WaterDepthCorners = 6;

    /// <summary>
    /// The vertices of the terrain for a layout under a theme. Deterministic: the same layout and theme
    /// always produce byte-identical arrays in the same surface order. Makes no engine object, so any
    /// thread may run it.
    /// </summary>
    /// <param name="options">Where the layout sits in the world and which of its tiles get grid
    /// lines. Null = the layout IS the board, at the world origin, gridded end to end.</param>
    /// <param name="debug">Optional sink for the cliff faces the build emits — see
    /// <see cref="TerrainDebugFaces"/>. Null (the normal case) records nothing.</param>
    internal static TerrainBuildContext Shape(
        MapLayout layout, MapThemeDefinition theme,
        TerrainMeshOptions? options = null, TerrainDebugFaces? debug = null)
    {
        ArgumentNullException.ThrowIfNull(layout);
        ArgumentNullException.ThrowIfNull(theme);

        int w = layout.Width;
        int h = layout.Height;
        var mass = MassShading.For(theme, options?.Field == true);

        var ctx = new TerrainBuildContext
        {
            Layout = layout,
            Theme = theme,
            HeightScale = theme.HeightScale,
            Width = w,
            Height = h,
            Field = options?.Field == true,
            SlopedShores = options?.SlopedShores == true,
            EffectiveSurfaces = EffectiveSurfaceGrid.Build(layout),
            Palette = new SurfacePalette(),
            Collision = new MeshBuffer(),
            Debug = debug,
            GridLines = options?.GridLineRect ?? new TileRect(0, 0, w, h),
            CornerMass = mass.Darken > 0f ? WallMass.Corners(layout) : null,
            MassTiles = mass.Tiles,
            MassVoidFrom = mass.VoidFrom,
            MassVoidSpan = mass.VoidSpan,
        };

        // The pass order below is load-bearing: the palette numbers its surfaces in first-touch order,
        // so moving a pass renames every surface after it.
        for (int x = 0; x < w; x++)
        {
            for (int y = 0; y < h; y++)
            {
                TileRole role = layout.GetTile(x, y);
                if (role == TileRole.Empty)
                {
                    GroundPass.RenderVoidTile(ctx, x, y);
                    continue;
                }

                var corners = layout.GetCornerHeights(x, y);
                SurfaceType surface = ctx.SurfaceAt(x, y);
                (Vector3 vSW, Vector3 vSE, Vector3 vNE, Vector3 vNW) = ctx.CornerWorld(x, y, corners);

                GroundPass.Render(ctx, x, y, role, surface, vSW, vSE, vNE, vNW);

                if (role == TileRole.Bridge)
                {
                    BridgePass.Render(ctx, x, y, corners, surface, vSW, vSE, vNE, vNW);
                    continue;
                }

                if (role == TileRole.Water)
                {
                    WaterPass.Render(ctx, x, y, corners, vSW, vSE, vNE, vNW);
                    continue;
                }

                CliffPass.Render(ctx, x, y, corners, surface, vSW, vSE, vNE, vNW);
            }
        }

        return ctx;
    }

    // ────────────────────────────── Mesh assembly ──────────────────────────────

    /// <summary>
    /// Add <paramref name="ctx"/>'s surfaces and their materials to <paramref name="visual"/>, yielding
    /// after each one. One autotiled ground texture spans the board and every non-water top face shares
    /// it: <paramref name="ground"/>, painted, or null for a theme with no textured surfaces, which keeps
    /// the per-surface flat colours.
    /// </summary>
    internal static IEnumerable<int> AddSurfaces(ArrayMesh visual, TerrainBuildContext ctx, GroundSheet? ground, TerrainMeshOptions options)
    {
        Material? bakedGround = null;
        if (ground != null)
        {
            bakedGround = GroundTextureBaker.Bake(ground, ctx.Layout, options.BakeOrigin ?? options.WorldOrigin, options.SludgeFlow);
            if (bakedGround is ShaderMaterial shaded)
            {
                var mass = MassShading.For(ctx.Theme, options.Field);
                shaded.SetShaderParameter(MassDarkenUniform, mass.Darken);
                shaded.SetShaderParameter(MassVoidUniform, MapMaterials.ToGodot(mass.Void));
            }
            yield return 0;
        }

        // Empty-surface compaction: Godot's AddSurfaceFromArrays rejects an empty vertex array, so a
        // palette slot that never received geometry (a biome with no water, say) is dropped and the
        // baked materials follow the surviving order.
        foreach (var (key, buffer) in ctx.Palette.Buffers)
        {
            if (buffer.IsEmpty) continue;
            buffer.AppendTo(visual, MaterialFor(ctx.Theme, key, bakedGround, options.WaterFlow, options.Field, ctx.Layout.RoomId != null));
            yield return visual.GetSurfaceCount();
        }
    }

    private static Material MaterialFor(MapThemeDefinition theme, PaletteKey key, Material? bakedGround, Vector2 waterFlow, bool field, bool waded) => key.Kind switch
    {
        FaceKind.Top when key.Surface != SurfaceType.Water && bakedGround != null => bakedGround,
        FaceKind.Top => MapMaterials.Top(theme, key.Surface, waterFlow, field, waded),
        FaceKind.Wall => MapMaterials.Wall(theme, key.Surface),
        FaceKind.RockStep => MapMaterials.FadingWall(MapMaterials.Wall(theme, key.Surface), MapMaterials.ToGodot(theme.VoidColor ?? default)),
        FaceKind.Void when theme.VoidColor is { } dark => MapMaterials.Void(dark),
        FaceKind.Void => bakedGround ?? MapMaterials.Top(theme, SurfaceType.Stone),
        FaceKind.TopGridLine => MapMaterials.TerrainOverlay(theme.TopGridLineColor, "terrain_grid_line"),
        FaceKind.EdgeStrip => MapMaterials.TerrainOverlay(theme.EdgeStripColor, "terrain_edge_strip"),
        _ => MapMaterials.TerrainOverlay(theme.CliffBandColor, "terrain_cliff_band"),
    };
}
