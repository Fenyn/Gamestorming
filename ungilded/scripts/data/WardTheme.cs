using System.Collections.Generic;
using PF2e.MapGen;

namespace Ungilded.Data;

/// <summary>The streets of the lower ward: worn cobbles, mud and a foul drain.</summary>
public static class WardTheme
{
    private const string Folder = "res://assets/textures/terrain/";

    private static readonly MapSurfaceStyle Mud = new()
    {
        Top = new(0.17f, 0.14f, 0.11f), Wall = new(0.12f, 0.1f, 0.08f),
        TopTextures = [Folder + "ward/mud_field.png"], WallTexture = Folder + "gs/stone_wall.png", WallTint = new(0.6f, 0.62f, 0.6f),
    };

    public static readonly MapThemeDefinition Ward = new()
    {
        BiomeId = "ward",
        DisplayName = "Lower ward",
        TilePx = 64,
        GroundOverlays = new Dictionary<string, string> { ["w1_ward"] = Folder + "ward/w1_dirt.png" },
        FieldWater = (new(0.1f, 0.105f, 0.05f), new(0.034f, 0.038f, 0.026f)),
        EnableTopGridLines = false,
        EdgeStripColor = new(0f, 0f, 0f, 0f),
        EnableCliffBands = false,
        VoidColor = new(0.02f, 0.02f, 0.022f),
        FallbackTop = Mud.Top,
        FallbackWall = Mud.Wall,
        Surfaces = new Dictionary<SurfaceType, MapSurfaceStyle>
        {
            [SurfaceType.Stone] = Mud with { Top = new(0.18f, 0.2f, 0.21f), TopTextures = [Folder + "ward/cobble_field.png"] },
            [SurfaceType.Dirt] = Mud,
            // Blocked tiles lie under the houses and count as grass (OpenAir).
            [SurfaceType.Grass] = Mud,
            [SurfaceType.Mud] = Mud,
            [SurfaceType.Wood] = Mud with { TopTextures = [Folder + "gs/wood_deck.png"], WallTexture = Folder + "gs/wood_beam.png" },
            [SurfaceType.Water] = new() { Top = new(0.09f, 0.12f, 0.08f, 0.9f), Wall = new(0.05f, 0.07f, 0.05f) },
        },
    };
}
