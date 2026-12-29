using System.Collections.Generic;
using PF2e.MapGen;

namespace Ungilded.Data;

/// <summary>
/// A plain sRGB colour. Deliberately NOT <c>Godot.Color</c>: themes are declarative data that the
/// headless generation/validation paths read without touching the engine. <see cref="Ungilded.Terrain.MapMaterials"/>
/// converts to <c>Godot.Color</c> at the one place a material is built (AlbedoColor from C# is
/// interpreted as sRGB, so these are authored as ordinary sRGB values — no linearization here).
/// </summary>
/// <param name="A">Alpha below 1 marks the colour as translucent: the material factory switches on
/// alpha blending from the colour alone, so overlays and tinted surfaces need no flag of their own.
/// It also carries through to the water shader's colour uniform.</param>
public readonly record struct MapColor(float R, float G, float B, float A = 1f);

/// <summary>Top-face and cliff-face looks for one <see cref="SurfaceType"/> in a theme.</summary>
public sealed record MapSurfaceStyle
{
    /// <summary>Colour of the tile's walkable top face — the look when <see cref="TopTextures"/> is
    /// empty, and the flat placeholder any headless/diagnostic path reads either way.</summary>
    public required MapColor Top { get; init; }

    /// <summary>Colour of cliff/wall faces belonging to tiles with this surface. Darker by convention.
    /// Flat fallback when <see cref="WallTexture"/> is null.</summary>
    public required MapColor Wall { get; init; }

    /// <summary>
    /// Seamless pixel-art variants for the top faces, one tile of art per board tile. The ground
    /// baker hashes a variant per tile, so two or three entries break up a large field of one
    /// surface. Null or empty leaves the surface untextured: it bakes as flat <see cref="Top"/>.
    /// This is the ONLY table of top textures — the baker holds no list of its own. Plain strings
    /// so the theme stays engine-free.
    /// </summary>
    public string[]? TopTextures { get; init; }

    /// <summary>True when <see cref="TopTextures"/> names at least one variant.</summary>
    public bool HasTopTexture => TopTextures is { Length: > 0 };

    /// <summary>Optional res:// path of a seamless texture for cliff/wall faces — the body art that
    /// repeats down a face of any depth.</summary>
    public string? WallTexture { get; init; }

    /// <summary>Optional res:// path of the wall's top-metre tile: the composed transition band
    /// where the walkable surface drapes over the wall art (grass overhang, earth crust). Rendered
    /// anchored to the cliff lip; null falls back to <see cref="WallTexture"/> all the way up.</summary>
    public string? WallTopTexture { get; init; }

    /// <summary>Metres one repeat of the wall textures covers, along the wall and down it.</summary>
    public (float Across, float Down) WallTileMetres { get; init; } = (1f, 1f);

    /// <summary>Multiplied over <see cref="WallTexture"/>.</summary>
    public MapColor WallTint { get; init; } = new(1f, 1f, 1f);

    /// <summary>A stone string course across the wall faces: its top this far below the wall's
    /// lip, metres, and its height. A height of 0 draws none.</summary>
    public float CourseDepth { get; init; }
    public float CourseHeight { get; init; }

    /// <summary>Top art for raised Wall tiles of this surface (pillar caps, the vault mass beyond
    /// the board), in place of <see cref="TopTextures"/>. Null or empty uses the floor art.</summary>
    public string[]? CapTextures { get; init; }

    /// <summary>The stone of string courses, kerbs and cut wall tops. Null uses <see cref="CapTextures"/>.</summary>
    public string? TrimTexture { get; init; }

    /// <summary>True when <see cref="CapTextures"/> names at least one variant.</summary>
    public bool HasCapTexture => CapTextures is { Length: > 0 };

    /// <summary>How wet the top face reads, 0 (matte) to 1 (sludge). The ground baker writes it
    /// into the atlas alpha; the ground shader turns it into gloss, and above 0.6 into a slow
    /// shimmer.</summary>
    public float Wetness { get; init; }

    /// <summary>Greyscale ripple mask the water shader scrolls across this surface's water. Only
    /// read for <see cref="SurfaceType.Water"/>; null keeps the flat water colour.</summary>
    public string? FlowTexture { get; init; }
}

/// <summary>
/// Visual theme for one generated biome: the flat placeholder palette the terrain mesh builder routes
/// geometry through, plus the height scale the whole 3D board agrees on.
///
/// Keyed by <c>BiomeId</c> — the same string <see cref="PF2e.MapGen.Biomes.MapGenRegistry"/> resolves,
/// so a biome and its look are joined by one id and nothing else. Engine-free by design (see
/// <see cref="MapColor"/>).
/// </summary>
public sealed record MapThemeDefinition
{
    /// <summary>Registry id of the biome this theme dresses ("forest", "sewer").</summary>
    public required string BiomeId { get; init; }

    public required string DisplayName { get; init; }

    /// <summary>Per-surface colours. Surfaces with no entry fall back to <see cref="FallbackTop"/>/<see cref="FallbackWall"/>.</summary>
    public required IReadOnlyDictionary<SurfaceType, MapSurfaceStyle> Surfaces { get; init; }

    /// <summary>Dirt laid over the ground of one map, by the map's id: a picture of the whole map, <see cref="TilePx"/> pixels a tile.</summary>
    public IReadOnlyDictionary<string, string> GroundOverlays { get; init; } = new Dictionary<string, string>();

    /// <summary>
    /// World Y units per corner-height unit. 0.125 puts one elevation
    /// (<see cref="PF2e.Grid.TileCornerHeights.UnitsPerElevation"/> = 4 units) at 0.5 m, which is the
    /// half-tile step the 1 tile = 1 m board (<c>GridSpace</c>) is built around.
    /// </summary>
    public float HeightScale { get; init; } = MapThemes.DefaultHeightScale;

    /// <summary>Pixels per board tile in the baked ground atlas. Every top texture of the theme
    /// is authored at this size.</summary>
    public int TilePx { get; init; } = 48;

    public MapColor FallbackTop { get; init; } = new(0.55f, 0.55f, 0.57f);
    public MapColor FallbackWall { get; init; } = new(0.35f, 0.35f, 0.38f);

    /// <summary>Unshaded colour of the floor drawn under an Empty tile, so no light reaches it.
    /// Null draws that floor as lit stone, the canyon floor of an open-air biome.</summary>
    public MapColor? VoidColor { get; init; }

    /// <summary>How far the top of solid masonry darkens with distance from open floor, 0..1: none
    /// at the floor's edge, all of it <see cref="WallMassTiles"/> tiles in. 0 leaves wall tops as
    /// lit as the floor.</summary>
    public float WallMassDarken { get; init; }

    /// <summary>Unshaded colour of the floor a field's cutaway shows where it drops masonry whole:
    /// about the darkened fill top as it renders, so a cut trench reads as the same rock. Null uses
    /// <see cref="VoidColor"/> there.</summary>
    public MapColor? CutFloorColor { get; init; }

    /// <summary>Tiles from open floor at which <see cref="WallMassDarken"/> is reached.</summary>
    public float WallMassTiles { get; init; } = 2f;

    /// <summary>On a walkable field: how far wall tops darken, the tiles from open floor at which
    /// that is reached, and the tiles past which they fade to <see cref="VoidColor"/> over
    /// <see cref="FieldMassVoidSpan"/> more. A field with no void colour keeps the battle values.</summary>
    public float FieldWallMassDarken { get; init; }
    public float FieldWallMassTiles { get; init; } = 2f;
    public float FieldMassVoidFrom { get; init; } = 2f;
    public float FieldMassVoidSpan { get; init; } = 1f;

    /// <summary>On a walkable field: how much lighter a cut wall top's edge is, and its width in
    /// metres. 0 keeps the cap shader's own rim.</summary>
    public float FieldCapRimLift { get; init; }
    public float FieldCapRimWidth { get; init; }

    // ── Overlays. Defaults are Unity's shipped MapTheme values: all three on, same widths, same
    //    near-black translucent colours. Unity built the overlay materials inside its palette rather
    //    than on the theme, so the colours were map-wide; they live here instead because a theme is
    //    where a look belongs, and a future biome can dial one down without touching the builder. ──

    /// <summary>Dark strips along cliff top edges — a depth cue at the lip of a drop.</summary>
    public bool EnableCliffEdgeStrips { get; init; } = true;

    /// <summary>Strip width as a fraction of tile size.</summary>
    public float CliffEdgeStripWidth { get; init; } = 0.08f;

    /// <summary>Colour of the cliff-lip strips.</summary>
    public MapColor EdgeStripColor { get; init; } = new(0f, 0f, 0f, 0.7f);

    /// <summary>Base colour of painted stone landmarks (a fallen column's fluted top), which the
    /// ground baker paints over the surface texture.</summary>
    public MapColor LandmarkStoneColor { get; init; } = new(0.57f, 0.56f, 0.49f);

    /// <summary>Mortar bands across cliff faces at each cubic-unit boundary (every 2 elevations).</summary>
    public bool EnableCliffBands { get; init; } = true;

    /// <summary>Band thickness in world units. Keep small; the bands are meant to be countable, not loud.</summary>
    public float CliffBandThickness { get; init; } = 0.03f;

    /// <summary>Colour of the cliff mortar bands.</summary>
    public MapColor CliffBandColor { get; init; } = new(0f, 0f, 0f, 0.35f);

    /// <summary>Per-tile lattice drawn on walkable top faces.</summary>
    public bool EnableTopGridLines { get; init; } = true;

    /// <summary>Grid-line width as a fraction of tile size.</summary>
    public float TopGridLineWidth { get; init; } = 0.025f;

    /// <summary>Colour of the top-face lattice.</summary>
    public MapColor TopGridLineColor { get; init; } = new(0f, 0f, 0f, 0.4f);

    /// <summary>Water of a walked field, thin at the shore and over deep ground; null uses the water style's own colour.</summary>
    public (MapColor Shallow, MapColor Deep)? FieldWater { get; init; }

    /// <summary>Water of a Freeplay room's battle board, and the paler water along its shore. Null draws the surface's flat colour.</summary>
    public (MapColor Water, MapColor Shore)? RoomWater { get; init; }

    /// <summary>The full style entry for a surface, or null when the theme has none (callers then
    /// fall back to <see cref="FallbackTop"/>/<see cref="FallbackWall"/> via the colour accessors).</summary>
    public MapSurfaceStyle? Style(SurfaceType surface) =>
        Surfaces.TryGetValue(surface, out var style) ? style : null;

    public MapColor TopColor(SurfaceType surface) =>
        Surfaces.TryGetValue(surface, out var style) ? style.Top : FallbackTop;

    public MapColor WallColor(SurfaceType surface) =>
        Surfaces.TryGetValue(surface, out var style) ? style.Wall : FallbackWall;
}

/// <summary>
/// The shipped map themes, one per biome id in <see cref="PF2e.MapGen.Biomes.MapGenRegistry"/>.
/// Placeholder flat colours — readable enough to judge terrain shape in a screenshot, and cheap to
/// replace once real materials exist.
/// </summary>
public static class MapThemes
{
    /// <summary>World Y per corner-height unit. Shared default; see <see cref="MapThemeDefinition.HeightScale"/>.</summary>
    public const float DefaultHeightScale = 0.125f;

    /// <summary>Open woodland: green tops, earthy banks, blue-green water.</summary>
    public static readonly MapThemeDefinition Forest = new()
    {
        BiomeId = "forest",
        DisplayName = "Woodland",
        TilePx = 64,
        FieldWater = (new(0.16f, 0.4f, 0.42f), new(0.07f, 0.24f, 0.33f)),
        RoomWater = (new(0.13f, 0.36f, 0.42f, 0.94f), new(0.36f, 0.48f, 0.38f, 0.65f)),
        // FFT tiles carry no drawn lattice; a faint one keeps squares countable.
        TopGridLineColor = new(0f, 0f, 0f, 0.14f),
        // A faint warm lip on every ledge instead of a dark one, as on FFT's block tops. Stronger
        // reads as a drawn UI line.
        EdgeStripColor = new(1f, 0.93f, 0.78f, 0.12f),
        // Grey like FFT's stone, a step darker than the grass around it.
        LandmarkStoneColor = new(0.34f, 0.35f, 0.37f),
        Surfaces = new Dictionary<SurfaceType, MapSurfaceStyle>
        {
            // Hand-painted Golden Skull textures (assets/textures/terrain/gs/, 64 px a tile; the
            // *_field textures span 4x4 tiles), imported by tools/art/import_goldenskull.py.
            [SurfaceType.Grass] = Style(new(0.33f, 0.55f, 0.24f), new(0.20f, 0.33f, 0.15f)) with
            {
                // One field spanning 4x4 tiles, not per-tile variants: variants read as a patchwork.
                TopTextures = Gs("grass_field"),
                WallTexture = EarthBank, WallTopTexture = TurfBankTop, WallTileMetres = BankMetres,
            },
            [SurfaceType.Dirt] = Style(new(0.48f, 0.36f, 0.24f), new(0.30f, 0.22f, 0.15f)) with
            {
                TopTextures = Gs("dirt_field"),
                WallTexture = EarthBank, WallTopTexture = EarthBankTop, WallTileMetres = BankMetres,
            },
            [SurfaceType.Stone] = Style(new(0.36f, 0.37f, 0.40f), new(0.35f, 0.35f, 0.38f)) with
            {
                TopTextures = Gs("stone_path"),
                WallTexture = Gs1("mossy_side"),
                WallTopTexture = Gs1("mossy_side_top"),
            },
            // Deck planks run crosswise to travel; the slab sides are the same planks rotated.
            [SurfaceType.Wood] = Style(new(0.62f, 0.46f, 0.28f), new(0.40f, 0.29f, 0.17f)) with
            {
                TopTextures = Gs("wood_deck"),
                WallTexture = Gs1("wood_beam"),
            },
            [SurfaceType.Water] = Style(new(0.16f, 0.38f, 0.62f, 0.8f), new(0.10f, 0.24f, 0.40f)),
            [SurfaceType.Mud] = Style(new(0.32f, 0.25f, 0.18f), new(0.20f, 0.16f, 0.11f)) with
            {
                TopTextures = Gs("mud_field"),
                WallTexture = EarthBank, WallTopTexture = EarthBankTop, WallTileMetres = BankMetres,
            },
            [SurfaceType.Sand] = Style(new(0.80f, 0.72f, 0.50f), new(0.58f, 0.51f, 0.34f)),
            [SurfaceType.Snow] = Style(new(0.90f, 0.92f, 0.95f), new(0.68f, 0.72f, 0.78f)),
            [SurfaceType.Lava] = Style(new(0.90f, 0.35f, 0.10f), new(0.42f, 0.13f, 0.05f)),
        },
    };

    /// <summary>Fields nobody has worked for years: the woodland's ground with field stone in place of its grey blocks.</summary>
    public static readonly MapThemeDefinition Farm = Forest with { BiomeId = "farm", DisplayName = "Overgrown farm", LandmarkStoneColor = new(0.45f, 0.42f, 0.36f) };

    /// <summary>Undercity drains: wet stone flags, brick walls, murky water, glossy sludge.</summary>
    public static readonly MapThemeDefinition Sewer = new()
    {
        BiomeId = "sewer",
        DisplayName = "Undercity Drain",
        TilePx = 64,
        TopGridLineColor = new(0f, 0f, 0f, 0.22f),
        EdgeStripColor = new(0.85f, 0.9f, 1f, 0.08f),
        CliffBandColor = new(0f, 0f, 0f, 0.2f),
        FallbackTop = new(0.40f, 0.41f, 0.43f),
        FallbackWall = new(0.24f, 0.25f, 0.27f),
        // The sewer look's background colour: the gap between rooms reads as solid dark.
        VoidColor = new(0.012f, 0.016f, 0.016f),
        // The fill between rooms reads as a dark mass, not as more floor.
        WallMassDarken = 0.65f,
        // On the field the rock between rooms goes near black, so torch light cannot lift it.
        FieldWallMassDarken = 0.9f,
        FieldWallMassTiles = 1.5f,
        FieldMassVoidFrom = 2f,
        FieldMassVoidSpan = 1f,
        FieldCapRimLift = 1.03f,
        FieldCapRimWidth = 0.025f,
        // Cut floors lie two or more tiles into the rock, where the field mass is near the void.
        CutFloorColor = new(0.025f, 0.03f, 0.03f),
        Surfaces = new Dictionary<SurfaceType, MapSurfaceStyle>
        {
            [SurfaceType.Grass] = Style(new(0.28f, 0.38f, 0.24f), new(0.17f, 0.24f, 0.15f)),
            [SurfaceType.Dirt] = Style(new(0.36f, 0.30f, 0.22f), new(0.22f, 0.18f, 0.13f)),
            // Golden Skull flags and bricks (assets/textures/terrain/sewer/, gs/), imported by
            // tools/art/import_sewer.py. The floor fields share one slab layout, so the per-tile
            // pick changes slab shading while the joints stay on the board grid.
            [SurfaceType.Stone] = Style(new(0.40f, 0.41f, 0.43f), new(0.24f, 0.25f, 0.27f)) with
            {
                TopTextures = Sw("floor_a", "floor_b", "floor_c"),
                CapTextures = Sw("rock_top"),
                TrimTexture = Sw1("cap"),
                WallTexture = Gs1("stone_wall"),
                WallTint = new(0.82f, 0.86f, 0.9f),
                CourseDepth = 0.55f,
                CourseHeight = 0.14f,
                Wetness = 0f,
            },
            [SurfaceType.Wood] = Style(new(0.46f, 0.35f, 0.22f), new(0.29f, 0.21f, 0.13f)),
            [SurfaceType.Water] = Style(new(0.2f, 0.33f, 0.27f, 0.86f), new(0.10f, 0.19f, 0.17f)) with
            {
                FlowTexture = Sw1("water_flow"),
            },
            [SurfaceType.Mud] = Style(new(0.20f, 0.20f, 0.12f), new(0.16f, 0.13f, 0.10f)) with
            {
                TopTextures = Sw("sludge"),
                WallTexture = Gs1("stone_wall"),
                WallTint = new(0.82f, 0.86f, 0.9f),
                Wetness = 1f,
            },
            [SurfaceType.Sand] = Style(new(0.62f, 0.57f, 0.42f), new(0.44f, 0.40f, 0.29f)),
            [SurfaceType.Snow] = Style(new(0.78f, 0.81f, 0.84f), new(0.56f, 0.60f, 0.65f)),
            [SurfaceType.Lava] = Style(new(0.90f, 0.35f, 0.10f), new(0.42f, 0.13f, 0.05f)),
        },
    };

    /// <summary>Every shipped theme by biome id.</summary>
    public static readonly IReadOnlyDictionary<string, MapThemeDefinition> All =
        new Dictionary<string, MapThemeDefinition>
        {
            [Forest.BiomeId] = Forest,
            [Sewer.BiomeId] = Sewer,
            [Farm.BiomeId] = Farm,
            [FarmThemes.Barn.BiomeId] = FarmThemes.Barn,
            [FarmThemes.Cellar.BiomeId] = FarmThemes.Cellar,
            [RoomThemes.Cave.BiomeId] = RoomThemes.Cave,
            [RoomThemes.Snow.BiomeId] = RoomThemes.Snow,
            [RoomThemes.Crypt.BiomeId] = RoomThemes.Crypt,
            [RoomThemes.Swamp.BiomeId] = RoomThemes.Swamp,
            [RoomThemes.Desert.BiomeId] = RoomThemes.Desert,
            [RoomThemes.Tomb.BiomeId] = RoomThemes.Tomb,
            [WardTheme.Ward.BiomeId] = WardTheme.Ward,
        };

    /// <summary>
    /// Theme for a biome id, falling back to <see cref="Forest"/> for an unknown id. A missing theme
    /// is a content bug, not a crash: the map still builds, in the wrong colours, and the caller keeps
    /// running. <see cref="TryGet"/> is the strict form.
    /// </summary>
    public static MapThemeDefinition Get(string? biomeId) =>
        biomeId != null && All.TryGetValue(biomeId, out var theme) ? theme : Forest;

    public static bool TryGet(string? biomeId, out MapThemeDefinition theme)
    {
        if (biomeId != null && All.TryGetValue(biomeId, out var found))
        {
            theme = found;
            return true;
        }
        theme = Forest;
        return false;
    }

    private static MapSurfaceStyle Style(MapColor top, MapColor wall) => new() { Top = top, Wall = wall };

    private static string Tex1(string name) => $"res://assets/textures/terrain/{name}.png";

    private static string[] Tex(params string[] names)
    {
        var paths = new string[names.Length];
        for (int i = 0; i < names.Length; i++) paths[i] = Tex1(names[i]);
        return paths;
    }

    /// <summary>Whether raised ground shows the drawn earth bank with its turf lip. False brings back the older cobble one.</summary>
    private static bool DrawnBanks => true;

    internal static string EarthBank => DrawnBanks ? Tex1("bank/earth") : Gs1("earth_side");
    internal static string? EarthBankTop => DrawnBanks ? Tex1("bank/earth_top") : null;
    internal static string TurfBankTop => DrawnBanks ? Tex1("bank/earth_turf") : Gs1("grass_side");
    internal static (float Across, float Down) BankMetres => DrawnBanks ? (8f, 3f) : (1f, 1f);

    private static string Gs1(string name) => Tex1($"gs/{name}");

    private static string Sw1(string name) => Tex1($"sewer/{name}");

    private static string[] Sw(params string[] names)
    {
        var paths = new string[names.Length];
        for (int i = 0; i < names.Length; i++) paths[i] = Sw1(names[i]);
        return paths;
    }

    private static string[] Gs(params string[] names)
    {
        var paths = new string[names.Length];
        for (int i = 0; i < names.Length; i++) paths[i] = Gs1(names[i]);
        return paths;
    }
}
