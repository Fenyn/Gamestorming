using System.Collections.Generic;
using PF2e.MapGen;

namespace Ungilded.Data;

/// <summary>The palettes of the farm's indoor rooms. The fields outside are <see cref="MapThemes.Farm"/>.</summary>
public static class FarmThemes
{
    private static readonly MapSurfaceStyle Dirt = new()
    {
        Top = new(0.48f, 0.36f, 0.24f), Wall = new(0.3f, 0.22f, 0.15f),
        TopTextures = [Tex("gs/dirt_field")], WallTexture = MapThemes.EarthBank, WallTopTexture = MapThemes.EarthBankTop, WallTileMetres = MapThemes.BankMetres,
    };

    private static readonly MapSurfaceStyle Boards = new()
    {
        Top = new(0.46f, 0.35f, 0.22f), Wall = new(0.36f, 0.26f, 0.16f),
        TopTextures = [Tex("gs/wood_deck")], CapTextures = [Tex("farm/loft_boards")], WallTexture = Tex("gs/wood_deck"),
    };

    private static readonly MapSurfaceStyle FieldStone = new()
    {
        Top = new(0.4f, 0.38f, 0.33f), Wall = new(0.42f, 0.4f, 0.35f),
        TopTextures = [Tex("gs/stone_path")], WallTexture = Tex("gs/cobble"),
    };

    /// <summary>Trodden earth between walls of upright boards.</summary>
    public static readonly MapThemeDefinition Barn = new()
    {
        BiomeId = "barn",
        DisplayName = "Barn",
        TilePx = 64,
        TopGridLineColor = new(0f, 0f, 0f, 0.15f),
        EdgeStripColor = new(1f, 0.93f, 0.78f, 0.12f),
        EnableCliffBands = false,
        FallbackTop = Dirt.Top,
        FallbackWall = Boards.Wall,
        VoidColor = new(0.02f, 0.016f, 0.012f),
        WallMassDarken = 0.55f,
        CutFloorColor = new(0.05f, 0.036f, 0.024f),
        Surfaces = new Dictionary<SurfaceType, MapSurfaceStyle> { [SurfaceType.Dirt] = Dirt, [SurfaceType.Wood] = Boards, [SurfaceType.Stone] = FieldStone },
    };

    /// <summary>Earth between walls of field stone.</summary>
    public static readonly MapThemeDefinition Cellar = Barn with
    {
        BiomeId = "cellar",
        DisplayName = "Root cellar",
        FallbackWall = FieldStone.Wall,
        VoidColor = new(0.014f, 0.012f, 0.012f),
        WallMassDarken = 0.65f,
        CutFloorColor = new(0.034f, 0.028f, 0.024f),
        Surfaces = new Dictionary<SurfaceType, MapSurfaceStyle>(Barn.Surfaces) { [SurfaceType.Stone] = FieldStone with { CapTextures = [Tex("bank/soil_top")] } },
    };

    private static string Tex(string name) => $"res://assets/textures/terrain/{name}.png";
}
