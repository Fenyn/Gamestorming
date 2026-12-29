using System.Collections.Generic;
using PF2e.MapGen;

namespace Ungilded.Data;

/// <summary>The terrain palettes of the themes whose boards are all authored rooms (<see cref="RoomCatalog"/>).
/// Their art comes from tools/art/import_rooms.py.</summary>
public static class RoomThemes
{
    /// <summary>The caves have walls of broken natural rock (tools/art/cave_wall.py). False brings back the fitted stones.</summary>
    private static readonly bool NaturalCaveWalls = true;

    /// <summary>The caves have ground of worn natural rock (tools/art/cave_floor.py). False brings back the rounded stones.</summary>
    private static readonly bool NaturalCaveFloors = true;

    /// <summary>Natural rock with loose earth and still, dark water.</summary>
    public static readonly MapThemeDefinition Cave = new()
    {
        BiomeId = "cave",
        DisplayName = "Cave",
        TilePx = 64,
        TopGridLineColor = new(0f, 0f, 0f, 0.2f),
        EdgeStripColor = new(1f, 0.92f, 0.8f, 0.1f),
        EnableCliffBands = false,
        FallbackTop = new(0.36f, 0.33f, 0.29f),
        FallbackWall = new(0.24f, 0.21f, 0.18f),
        VoidColor = new(0.012f, 0.012f, 0.014f),
        WallMassDarken = 0.65f,
        CutFloorColor = new(0.03f, 0.027f, 0.025f),
        Surfaces = new Dictionary<SurfaceType, MapSurfaceStyle>
        {
            [SurfaceType.Stone] = new()
            {
                Top = new(0.36f, 0.33f, 0.29f), Wall = new(0.24f, 0.21f, 0.18f),
                TopTextures = [Tex(NaturalCaveFloors ? "cave/rock_ground" : "cave/rock_field")], CapTextures = [Tex(NaturalCaveFloors ? "cave/rock_top" : "cave/cap")],
                WallTexture = Tex(NaturalCaveWalls ? "cave/rock_face" : "cave/rock_side"), WallTopTexture = NaturalCaveWalls ? Tex("cave/rock_face_top") : null,
                WallTileMetres = NaturalCaveWalls ? (8f, 3f) : (1f, 1f),
                WallTint = new(1.15f, 1.12f, 1.1f),
            },
            [SurfaceType.Dirt] = new()
            {
                Top = new(0.33f, 0.27f, 0.2f), Wall = new(0.22f, 0.18f, 0.13f),
                TopTextures = [Tex("gs/dirt_field")], WallTexture = MapThemes.EarthBank, WallTopTexture = MapThemes.EarthBankTop, WallTileMetres = MapThemes.BankMetres,
            },
            // Outside the cave mouth.
            [SurfaceType.Grass] = new()
            {
                Top = new(0.3f, 0.42f, 0.2f), Wall = new(0.22f, 0.18f, 0.13f),
                TopTextures = [Tex("gs/grass_field")], WallTexture = MapThemes.EarthBank, WallTopTexture = MapThemes.TurfBankTop, WallTileMetres = MapThemes.BankMetres,
            },
            [SurfaceType.Mud] = new()
            {
                Top = new(0.25f, 0.21f, 0.16f), Wall = new(0.18f, 0.15f, 0.11f),
                TopTextures = [Tex("gs/mud_field")], WallTexture = MapThemes.EarthBank, WallTopTexture = MapThemes.EarthBankTop, WallTileMetres = MapThemes.BankMetres,
            },
            [SurfaceType.Water] = new() { Top = new(0.14f, 0.33f, 0.4f, 0.82f), Wall = new(0.08f, 0.18f, 0.22f), FlowTexture = Tex("sewer/water_flow") },
            [SurfaceType.Wood] = new()
            {
                Top = new(0.46f, 0.35f, 0.22f), Wall = new(0.29f, 0.21f, 0.13f),
                TopTextures = [Tex("gs/wood_deck")], WallTexture = Tex("gs/wood_beam"),
            },
        },
    };

    /// <summary>Snow over grey rock, with ice on still water.</summary>
    public static readonly MapThemeDefinition Snow = new()
    {
        BiomeId = "snow",
        DisplayName = "Snowfield",
        TilePx = 64,
        TopGridLineColor = new(0.1f, 0.2f, 0.35f, 0.16f),
        EdgeStripColor = new(1f, 1f, 1f, 0.16f),
        EnableCliffBands = false,
        LandmarkStoneColor = new(0.42f, 0.47f, 0.5f),
        Surfaces = new Dictionary<SurfaceType, MapSurfaceStyle>
        {
            [SurfaceType.Snow] = new()
            {
                Top = new(0.77f, 0.82f, 0.86f), Wall = new(0.3f, 0.38f, 0.38f),
                TopTextures = [Tex("snow/snow_field")], WallTexture = Tex("snow/ledge"), WallTopTexture = Tex("snow/ledge_top"), WallTileMetres = (8f, 3f),
            },
            [SurfaceType.Ice] = new()
            {
                Top = new(0.49f, 0.67f, 0.78f), Wall = new(0.3f, 0.5f, 0.6f),
                TopTextures = [Tex("snow/ice_sheet")], WallTexture = Tex("snow/ledge"), WallTopTexture = Tex("snow/ledge_top"), WallTileMetres = (8f, 3f), Wetness = 0.45f,
            },
            [SurfaceType.Stone] = new()
            {
                Top = new(0.36f, 0.37f, 0.40f), Wall = new(0.3f, 0.38f, 0.38f),
                TopTextures = [Tex("gs/stone_path")], WallTexture = Tex("snow/ledge"), WallTopTexture = Tex("snow/ledge_top"), WallTileMetres = (8f, 3f),
            },
            [SurfaceType.Wood] = new()
            {
                Top = new(0.46f, 0.35f, 0.22f), Wall = new(0.29f, 0.21f, 0.13f),
                TopTextures = [Tex("gs/wood_deck")], WallTexture = Tex("gs/wood_beam"),
            },
            [SurfaceType.Water] = new() { Top = new(0.13f, 0.34f, 0.47f, 0.88f), Wall = new(0.08f, 0.2f, 0.3f) },
        },
    };

    /// <summary>Cracked burial slabs between walls of grey brick.</summary>
    public static readonly MapThemeDefinition Crypt = new()
    {
        BiomeId = "crypt",
        DisplayName = "Crypt",
        TilePx = 64,
        TopGridLineColor = new(0f, 0f, 0f, 0.2f),
        EdgeStripColor = new(0.9f, 0.92f, 1f, 0.12f),
        EnableCliffBands = false,
        FallbackTop = new(0.37f, 0.38f, 0.43f),
        FallbackWall = new(0.24f, 0.25f, 0.29f),
        VoidColor = new(0.012f, 0.012f, 0.016f),
        WallMassDarken = 0.65f,
        CutFloorColor = new(0.027f, 0.027f, 0.032f),
        Surfaces = new Dictionary<SurfaceType, MapSurfaceStyle>
        {
            [SurfaceType.Stone] = new()
            {
                Top = new(0.37f, 0.38f, 0.43f), Wall = new(0.24f, 0.25f, 0.29f),
                TopTextures = [Tex("crypt/slab_field")], CapTextures = [Tex("crypt/rock_top")], WallTexture = Tex("crypt/brick_side"),
            },
            [SurfaceType.Water] = new() { Top = new(0.12f, 0.24f, 0.3f, 0.8f), Wall = new(0.07f, 0.13f, 0.17f), FlowTexture = Tex("sewer/water_flow") },
        },
    };

    /// <summary>Wet grass and mud round murky water, with old green stone.</summary>
    public static readonly MapThemeDefinition Swamp = new()
    {
        BiomeId = "swamp",
        DisplayName = "Swamp",
        TilePx = 64,
        TopGridLineColor = new(0f, 0f, 0f, 0.16f),
        EdgeStripColor = new(0.9f, 1f, 0.75f, 0.12f),
        EnableCliffBands = false,
        LandmarkStoneColor = new(0.33f, 0.42f, 0.38f),
        Surfaces = new Dictionary<SurfaceType, MapSurfaceStyle>
        {
            [SurfaceType.Grass] = new()
            {
                Top = new(0.27f, 0.38f, 0.2f), Wall = new(0.2f, 0.18f, 0.12f),
                TopTextures = [Tex("swamp/grass_field")], WallTexture = Tex("swamp/bank/earth"), WallTopTexture = Tex("swamp/bank/earth_turf"), WallTileMetres = (8f, 3f),
            },
            [SurfaceType.Dirt] = new()
            {
                Top = new(0.32f, 0.27f, 0.18f), Wall = new(0.2f, 0.17f, 0.11f),
                TopTextures = [Tex("swamp/wet_earth")], Wetness = 0.25f, WallTexture = Tex("swamp/bank/earth"), WallTopTexture = Tex("swamp/bank/earth_top"), WallTileMetres = (8f, 3f),
            },
            [SurfaceType.Mud] = new()
            {
                Top = new(0.22f, 0.2f, 0.13f), Wall = new(0.16f, 0.14f, 0.09f),
                TopTextures = [Tex("swamp/wet_mud")], WallTexture = Tex("swamp/bank/earth"), WallTopTexture = Tex("swamp/bank/earth_top"), WallTileMetres = (8f, 3f), Wetness = 0.4f,
            },
            [SurfaceType.Stone] = new()
            {
                Top = new(0.33f, 0.42f, 0.38f), Wall = new(0.2f, 0.27f, 0.24f),
                TopTextures = [Tex("swamp/slab_field")], WallTexture = Tex("swamp/brick_side"),
            },
            [SurfaceType.Wood] = new()
            {
                Top = new(0.4f, 0.35f, 0.24f), Wall = new(0.26f, 0.22f, 0.15f),
                TopTextures = [Tex("swamp/deck")], WallTexture = Tex("gs/wood_beam"),
            },
            [SurfaceType.Water] = new() { Top = new(0.13f, 0.21f, 0.13f, 0.9f), Wall = new(0.08f, 0.12f, 0.07f) },
        },
    };

    /// <summary>Open sand and packed road between brown rock.</summary>
    public static readonly MapThemeDefinition Desert = new()
    {
        BiomeId = "desert",
        DisplayName = "Desert",
        TilePx = 64,
        TopGridLineColor = new(0.25f, 0.14f, 0.05f, 0.16f),
        EdgeStripColor = new(1f, 0.95f, 0.8f, 0.14f),
        EnableCliffBands = false,
        LandmarkStoneColor = new(0.65f, 0.55f, 0.4f),
        RoomWater = (new(0.11f, 0.43f, 0.48f, 0.97f), new(0.55f, 0.66f, 0.47f, 0.8f)),
        Surfaces = new Dictionary<SurfaceType, MapSurfaceStyle>
        {
            [SurfaceType.Sand] = new()
            {
                Top = new(0.8f, 0.67f, 0.47f), Wall = new(0.42f, 0.34f, 0.22f),
                TopTextures = [Tex("desert/sand_field")], WallTexture = Tex("desert/canyon"), WallTopTexture = Tex("desert/canyon_top"), WallTileMetres = (8f, 3f),
            },
            [SurfaceType.Dirt] = new()
            {
                Top = new(0.67f, 0.53f, 0.36f), Wall = new(0.42f, 0.34f, 0.22f),
                TopTextures = [Tex("desert/packed_road")], WallTexture = Tex("desert/canyon"), WallTopTexture = Tex("desert/canyon_top"), WallTileMetres = (8f, 3f),
            },
            [SurfaceType.Stone] = new()
            {
                Top = new(0.65f, 0.55f, 0.41f), Wall = new(0.6f, 0.48f, 0.32f),
                TopTextures = [Tex("desert/paving_field")], WallTexture = Tex("tomb/block_side"),
            },
            [SurfaceType.Wood] = new()
            {
                Top = new(0.46f, 0.35f, 0.22f), Wall = new(0.29f, 0.21f, 0.13f),
                TopTextures = [Tex("gs/wood_deck")], WallTexture = Tex("gs/wood_beam"),
            },
            [SurfaceType.Water] = new() { Top = new(0.13f, 0.5f, 0.55f, 0.96f), Wall = new(0.08f, 0.3f, 0.33f) },
        },
    };

    /// <summary>Warm sandstone under a carved and painted frieze, with sand blown in from outside.</summary>
    public static readonly MapThemeDefinition Tomb = new()
    {
        BiomeId = "tomb",
        RoomWater = (new(0.1f, 0.36f, 0.4f, 0.95f), new(0.36f, 0.55f, 0.47f, 0.7f)),
        DisplayName = "Sand tomb",
        TilePx = 64,
        TopGridLineColor = new(0.2f, 0.1f, 0.03f, 0.2f),
        EdgeStripColor = new(1f, 0.92f, 0.72f, 0.14f),
        EnableCliffBands = false,
        FallbackTop = new(0.64f, 0.5f, 0.33f),
        FallbackWall = new(0.6f, 0.47f, 0.3f),
        VoidColor = new(0.016f, 0.012f, 0.008f),
        WallMassDarken = 0.65f,
        CutFloorColor = new(0.035f, 0.026f, 0.018f),
        Surfaces = new Dictionary<SurfaceType, MapSurfaceStyle>
        {
            [SurfaceType.Stone] = new()
            {
                Top = new(0.64f, 0.5f, 0.33f), Wall = new(0.6f, 0.47f, 0.3f),
                TopTextures = [Tex("tomb/floor_field")], CapTextures = [Tex("tomb/rock_top")], WallTexture = Tex("tomb/block_side"), WallTopTexture = Tex("tomb/frieze"),
            },
            [SurfaceType.Dirt] = new()
            {
                Top = new(0.8f, 0.67f, 0.47f), Wall = new(0.6f, 0.47f, 0.3f),
                TopTextures = [Tex("desert/sand_field")], WallTexture = Tex("tomb/block_side"),
            },
            [SurfaceType.Sand] = new()
            {
                Top = new(0.8f, 0.67f, 0.47f), Wall = new(0.6f, 0.47f, 0.3f),
                TopTextures = [Tex("desert/sand_field")], WallTexture = Tex("tomb/block_side"),
            },
            [SurfaceType.Water] = new() { Top = new(0.12f, 0.42f, 0.46f, 0.82f), Wall = new(0.07f, 0.24f, 0.27f) },
        },
    };

    private static string Tex(string name) => $"res://assets/textures/terrain/{name}.png";
}
