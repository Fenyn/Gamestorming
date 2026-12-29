using System.Collections.Generic;
using Ungilded.Data;
using Godot;
using PF2e.Grid;
using PF2e.MapGen;

namespace Ungilded.Terrain;

/// <summary>
/// Builds the materials a themed terrain mesh is baked with: flat lit <see cref="StandardMaterial3D"/>
/// for tops and cliffs, the wave <see cref="ShaderMaterial"/> for water tops, and unshaded translucent
/// overlays for the grid lines, cliff-lip strips and mortar bands.
///
/// Terrain meshes are unique per encounter, so their materials are baked onto the mesh surfaces by
/// <see cref="TerrainMeshBuilder"/> (<c>SurfaceSetMaterial</c>) rather than overridden on the
/// MeshInstance3D. Shared meshes — the pooled highlight quads in <c>GridOverlay3D</c> — do the
/// opposite and carry no baked material; the two cases are deliberately NOT uniform.
///
/// Colours are authored as ordinary sRGB (<see cref="MapColor"/>): <c>AlbedoColor</c> assigned from
/// C# is interpreted as sRGB, and the water shader's <c>source_color</c> uniform hint does the same,
/// so no conversion happens here.
///
/// Every material this class returns is CACHED and SHARED: two encounters in the same biome get the
/// same StandardMaterial3D/ShaderMaterial instance instead of a fresh copy per map. Callers must
/// therefore treat a returned material as read-only — assign it, never write to it. A node that
/// needs to animate a colour (unit rings, HP bars) builds its own material instead. The one
/// per-encounter material is the baked ground texture, which <see cref="GroundTextureBaker"/> owns.
/// </summary>
public static class MapMaterials
{
    /// <summary>Identity of a shared material: what kind it is, which palette entry it dresses, and
    /// the colour it carries. Textured walls key on the theme id and surface, because their look
    /// comes from the whole <see cref="MapSurfaceStyle"/> and not from one colour. Water also keys
    /// on its flow velocity, so boards that flow different ways never share one.</summary>
    private readonly record struct MaterialKey(string Kind, string Id, MapColor Color, Vector2 Flow = default);

    /// <summary>Shared materials by identity. Static for the process: a terrain material is pure
    /// look, so it outlives the encounter that first asked for it.</summary>
    private static readonly Dictionary<MaterialKey, Material> Cache = new();

    /// <summary>The wave shader applied to water top faces.</summary>
    public const string WaterShaderPath = "res://assets/shaders/terrain_water.gdshader";

    /// <summary>The water of a walkable field: the same wave, tinted by the depth under it.</summary>
    public const string DeepWaterShaderPath = "res://assets/shaders/terrain_water_deep.gdshader";

    private const string WaterColorUniform = "water_color";

    /// <summary>Depth (world metres) the surface art drapes down a cliff face: one elevation.</summary>
    private const string DrapeDepthUniform = "drape_depth";

    /// <summary>Loaded shaders by path. A path that failed once is cached as null and never
    /// reported twice — a missing shader costs its effect, not a wall of errors per frame.</summary>
    private static readonly Dictionary<string, Shader?> ShaderCache = new();

    /// <summary>
    /// Load a terrain shader once and keep it. Returns null and reports the path once when the asset
    /// is missing, so every caller can fall back on its own.
    /// </summary>
    public static Shader? LoadShader(string path)
    {
        if (ShaderCache.TryGetValue(path, out var cached)) return cached;

        var shader = ResourceLoader.Load<Shader>(path);
        ShaderCache[path] = shader;
        if (shader == null)
            GD.PushError($"[MapMaterials] shader missing at {path}; the effect it drives is skipped.");
        return shader;
    }

    /// <summary>
    /// Material for the top (walkable) faces of tiles with this surface. Water gets the animated
    /// shader — its surface, its map-edge depth band and its under-bridge fill all share one material
    /// so they displace together and never open a seam. Every other top face is a flat palette
    /// colour: a textured surface never reaches here, because <see cref="GroundTextureBaker"/> bakes
    /// all of them into one board-wide material. <paramref name="waterFlow"/> is the water's scroll
    /// velocity (see <see cref="Water"/>); <paramref name="field"/> picks the depth-tinted shader and
    /// <paramref name="waded"/> clouds it enough to hide the legs of whoever stands in it.
    /// </summary>
    public static Material Top(MapThemeDefinition theme, SurfaceType surface, Vector2 waterFlow = default, bool field = false, bool waded = false) =>
        surface == SurfaceType.Water
            ? field && theme.FieldWater is { } water
                ? Water(water.Shallow, theme.Style(surface)?.FlowTexture, waterFlow, true, water.Deep, waded)
                : !field && waded && theme.RoomWater is { } room ? Water(room.Water, RippleTexture, waterFlow, shore: room.Shore)
                : Water(theme.TopColor(surface), theme.Style(surface)?.FlowTexture, waterFlow, field, null, waded)
            : Build(theme.TopColor(surface), $"terrain_top_{surface}");

    /// <summary>The lip-anchored cliff shader (see terrain_wall.gdshader).</summary>
    public const string WallShaderPath = "res://assets/shaders/terrain_wall.gdshader";

    /// <summary>
    /// Material for cliff faces belonging to tiles with this surface. Never animated. A textured
    /// wall renders through the lip-anchored wall shader: the mesh's wall UVs put V = 0 at the top
    /// lip, the first metre samples the surface's transition tile (grass/earth draping over the wall
    /// art) and deeper metres repeat the body texture.
    /// </summary>
    public static Material Wall(MapThemeDefinition theme, SurfaceType surface)
    {
        var key = new MaterialKey("wall", $"{theme.BiomeId}/{surface}", default);
        if (Cache.TryGetValue(key, out var shared)) return shared;
        var built = BuildWall(theme, surface);
        Cache[key] = built;
        return built;
    }

    private static Material BuildWall(MapThemeDefinition theme, SurfaceType surface)
    {
        var style = theme.Style(surface);
        if (style?.WallTexture == null)
            return Build(theme.WallColor(surface), $"terrain_wall_{surface}");

        var shader = LoadShader(WallShaderPath);
        var body = ResourceLoader.Load<Texture2D>(style.WallTexture);
        if (shader == null || body == null)
        {
            if (body == null)
                GD.PushError($"[MapMaterials] wall texture missing at {style.WallTexture}; using flat colour.");
            return Build(theme.WallColor(surface), $"terrain_wall_{surface}");
        }

        var top = style.WallTopTexture != null
            ? ResourceLoader.Load<Texture2D>(style.WallTopTexture) ?? body
            : body;

        var material = new ShaderMaterial { ResourceName = $"terrain_wall_{surface}", Shader = shader };
        material.SetShaderParameter("top_texture", top);
        material.SetShaderParameter("body_texture", body);
        material.SetShaderParameter("tint", ToGodot(style.WallTint));
        material.SetShaderParameter("tile_metres", new Vector2(style.WallTileMetres.Across, style.WallTileMetres.Down));
        material.SetShaderParameter(
            DrapeDepthUniform, theme.HeightScale * TileCornerHeights.UnitsPerElevation);
        if (style.CourseHeight > 0f && style.HasCapTexture
            && ResourceLoader.Load<Texture2D>(style.TrimTexture ?? style.CapTextures![0]) is { } course)
        {
            material.SetShaderParameter("course_texture", course);
            material.SetShaderParameter("course_depth", style.CourseDepth);
            material.SetShaderParameter("course_height", style.CourseHeight);
        }
        return material;
    }

    /// <summary>
    /// Flat lit material for one palette colour. Alpha below 1 switches on alpha blending — keying
    /// transparency off the colour keeps translucency from being a special case in the builder.
    /// Roughness 1 / metallic 0 so the placeholder palette reads as matte blocking colour.
    /// </summary>
    public static StandardMaterial3D Build(MapColor color, string resourceName)
    {
        var key = new MaterialKey("flat", resourceName, color);
        if (Cache.TryGetValue(key, out var shared)) return (StandardMaterial3D)shared;

        bool translucent = color.A < 1f;
        var material = new StandardMaterial3D
        {
            ResourceName = resourceName,
            AlbedoColor = ToGodot(color),
            Roughness = 1f,
            Metallic = 0f,
            Transparency = translucent
                ? BaseMaterial3D.TransparencyEnum.Alpha
                : BaseMaterial3D.TransparencyEnum.Disabled,
        };
        Cache[key] = material;
        return material;
    }

    /// <summary>Unshaded opaque colour for the floor under Empty tiles: no light, fog or halo
    /// changes it.</summary>
    public static StandardMaterial3D Void(MapColor color)
    {
        var key = new MaterialKey("void", "terrain_void", color);
        if (Cache.TryGetValue(key, out var shared)) return (StandardMaterial3D)shared;

        var material = new StandardMaterial3D
        {
            ResourceName = "terrain_void",
            AlbedoColor = ToGodot(color),
            ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
            DisableFog = true,
        };
        Cache[key] = material;
        return material;
    }

    /// <summary>The cut wall top: <see cref="StoneTrim"/> drawn only while cut, rimmed. On a field its
    /// rim is the theme's fainter field rim (<see cref="MapThemeDefinition.FieldCapRimLift"/>), so
    /// cut caps do not draw a pale outline round every pier, and the stone fades to the theme's
    /// <see cref="MapThemeDefinition.VoidColor"/> over a tile from floor.</summary>
    public static Material? CutawayCap(MapThemeDefinition theme, float shade, bool field)
    {
        if (!field || theme.FieldCapRimLift <= 0f) return StoneTrim(theme, "cutaway_cap", shade, always: false);
        if (StoneTrim(theme, "cutaway_cap_field", shade, always: false) is not ShaderMaterial cap) return null;
        cap.SetShaderParameter(RimLiftUniform, theme.FieldCapRimLift);
        cap.SetShaderParameter(RimWidthUniform, theme.FieldCapRimWidth);
        if (theme.VoidColor is { } dark)
        {
            cap.SetShaderParameter(FrontFadeUniform, true);
            cap.SetShaderParameter(FrontVoidUniform, ToGodot(dark));
        }
        return cap;
    }

    private const string RimLiftUniform = "rim_lift";
    private const string RimWidthUniform = "rim_width";

    /// <summary>A copy of a wall material whose faces fade to <paramref name="dark"/> by their vertex red.</summary>
    internal static Material FadingWall(Material wall, Color dark)
    {
        if (wall is not ShaderMaterial || wall.Duplicate() is not ShaderMaterial fading) return wall;
        fading.SetShaderParameter(FrontFadeUniform, true);
        fading.SetShaderParameter(FrontVoidUniform, dark);
        return fading;
    }

    /// <summary>The fade of a field's cut rock, in cutaway_cap.gdshader and terrain_wall.gdshader.</summary>
    internal const string FrontFadeUniform = "front_fade", FrontVoidUniform = "front_void";

    /// <summary>The floor the cutaway draws where it drops masonry to its foot. On a field, the
    /// theme's unshaded <see cref="MapThemeDefinition.CutFloorColor"/> when it has one, so a cut
    /// trench reads as the same rock as the fill behind it and no torch draws rings on it. Otherwise the theme's <see cref="Void"/> when it has one, so no light
    /// shows there, else a lit ground colour.</summary>
    public static Material CutawayFloor(MapThemeDefinition theme, MapColor ground, bool field)
    {
        if (field && theme.CutFloorColor is { } rock) return Void(rock);
        return theme.VoidColor is { } dark ? Void(dark) : Build(ground, "cutaway_void");
    }

    /// <summary>The terrain overlay shader: <see cref="Overlay"/>'s look, plus the cutaway.</summary>
    public const string OverlayShaderPath = "res://assets/shaders/terrain_overlay.gdshader";

    /// <summary>The cut wall top (see cutaway_cap.gdshader).</summary>
    public const string CutawayCapShaderPath = "res://assets/shaders/cutaway_cap.gdshader";

    /// <summary>
    /// Overlay for the terrain mesh's grid lines, lip strips and mortar bands: the same unshaded
    /// translucent colour as <see cref="Overlay"/>, through a shader that drops it where the cutaway
    /// removes the wall under it. Falls back to <see cref="Overlay"/> if the shader is missing.
    /// </summary>
    public static Material TerrainOverlay(MapColor color, string resourceName)
    {
        var key = new MaterialKey("terrain_overlay", resourceName, color);
        if (Cache.TryGetValue(key, out var shared)) return shared;

        var shader = LoadShader(OverlayShaderPath);
        if (shader == null) return Overlay(color, resourceName);
        var material = new ShaderMaterial { ResourceName = resourceName, Shader = shader, RenderPriority = 1 };
        material.SetShaderParameter("overlay_color", ToGodot(color));
        Cache[key] = material;
        return material;
    }

    /// <summary>Stone trim in the cap shader: a cut wall's cap (<paramref name="always"/> false,
    /// drawn only while cut, rimmed) or a channel kerb (always drawn). <paramref name="shade"/>
    /// scales the theme's wall tint. Null when the theme has no textured stone.</summary>
    public static Material? StoneTrim(MapThemeDefinition theme, string resourceName, float shade, bool always)
    {
        var key = new MaterialKey(resourceName, theme.BiomeId, new MapColor(shade, shade, shade));
        if (Cache.TryGetValue(key, out var shared)) return shared;

        var style = theme.Style(SurfaceType.Stone);
        string? art = style?.HasCapTexture == true ? style.TrimTexture ?? style.CapTextures![0]
            : style?.TopTextures is { Length: > 0 } tops ? tops[0] : null;
        var shader = LoadShader(CutawayCapShaderPath);
        var texture = art == null ? null : ResourceLoader.Load<Texture2D>(art);
        if (shader == null || texture == null) return null;

        var material = new ShaderMaterial { ResourceName = resourceName, Shader = shader };
        material.SetShaderParameter("cap_texture", texture);
        var tint = style!.WallTint;
        material.SetShaderParameter("tint", new Color(tint.R * shade, tint.G * shade, tint.B * shade));
        material.SetShaderParameter("always_drawn", always);
        Cache[key] = material;
        return material;
    }

    /// <summary>
    /// Overlay material: unshaded (a lattice line must read the same on a lit slope and a shaded one),
    /// alpha-blended, and at render priority 1 so it draws after the terrain and the water it decorates
    /// rather than fighting them for the same depth.
    /// </summary>
    public static StandardMaterial3D Overlay(MapColor color, string resourceName)
    {
        var key = new MaterialKey("overlay", resourceName, color);
        if (Cache.TryGetValue(key, out var shared)) return (StandardMaterial3D)shared;

        var material = new StandardMaterial3D
        {
            ResourceName = resourceName,
            AlbedoColor = ToGodot(color),
            ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
            Transparency = BaseMaterial3D.TransparencyEnum.Alpha,
            RenderPriority = 1,
        };
        Cache[key] = material;
        return material;
    }

    /// <summary>
    /// Wave material for water tops: the theme's water colour driven through
    /// <see cref="WaterShaderPath"/>. Falls back to the flat translucent material if the shader is
    /// missing, so a broken asset path costs the animation and not the map. <paramref name="flow"/>
    /// is the world XZ velocity the flow mask scrolls at; zero keeps the shader's default.
    /// </summary>
    public static Material Water(MapColor color, string? flowTexture = null, Vector2 flow = default, bool field = false, MapColor? deep = null, bool waded = false, MapColor? shore = null)
    {
        var shader = LoadShader(field ? DeepWaterShaderPath : WaterShaderPath);
        if (shader == null) return Build(color, "terrain_top_Water");

        var key = new MaterialKey(field ? $"deep_water{deep}{waded}" : $"water{shore}", flowTexture ?? "terrain_water", color, flow);
        if (Cache.TryGetValue(key, out var shared)) return shared;

        var material = new ShaderMaterial { ResourceName = "terrain_water", Shader = shader };
        material.SetShaderParameter(WaterColorUniform, ToGodot(color));
        if (deep is { } floor) material.SetShaderParameter(DeepColorUniform, ToGodot(floor));
        if (shore is { } edge)
        {
            material.SetShaderParameter(ShoreColorUniform, ToGodot(edge));
            material.SetShaderParameter(ShoreMetresUniform, ShoreMetres);
        }
        if (field && waded)
        {
            material.SetShaderParameter(DeepMetresUniform, WadedDeepMetres);
            material.SetShaderParameter(ShallowAlphaUniform, WadedShallowAlpha);
        }
        if (flow != Vector2.Zero) material.SetShaderParameter(FlowVelocityUniform, flow);
        if (flowTexture != null)
        {
            var mask = ResourceLoader.Load<Texture2D>(flowTexture);
            if (mask == null)
                GD.PushError($"[MapMaterials] water flow texture missing at {flowTexture}; water stays flat.");
            else
            {
                material.SetShaderParameter(FlowTextureUniform, mask);
                material.SetShaderParameter(FlowStrengthUniform, shore == null ? FlowStrength : PondRippleStrength);
            }
        }
        Cache[key] = material;
        return material;
    }

    private const string RippleTexture = "res://assets/textures/terrain/sewer/water_flow.png";
    private const string ShoreColorUniform = "shore_color";
    private const string ShoreMetresUniform = "shore_metres";
    private const float ShoreMetres = 0.55f;
    private const float PondRippleStrength = 0.3f;
    private const string DeepColorUniform = "deep_color";
    private const string DeepMetresUniform = "deep_metres";
    private const string ShallowAlphaUniform = "shallow_alpha";
    private const float WadedDeepMetres = 0.3f;
    private const float WadedShallowAlpha = 0.6f;
    private const string FlowTextureUniform = "flow_texture";
    private const string FlowStrengthUniform = "flow_strength";
    public const string FlowVelocityUniform = "flow_velocity";

    /// <summary>How far the flow mask brightens and darkens the water colour.</summary>
    private const float FlowStrength = 0.55f;

    /// <summary>sRGB theme colour to engine colour. The single conversion point.</summary>
    public static Color ToGodot(MapColor color) => new(color.R, color.G, color.B, color.A);
}
