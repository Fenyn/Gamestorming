using System.Collections.Generic;
using Ungilded.Data;
using PF2e.MapGen;

namespace Ungilded.Terrain;

/// <summary>Optional drifting-particle scenery a backdrop theme can ask for.</summary>
public enum BackdropParticleKind
{
    None,

    /// <summary>Slow ambient motes drifting over the board (pollen / dust in a shaft of light).</summary>
    Motes,
}

/// <summary>One tile-decor sprite: art path under assets/sprites/decor/, its pick weight inside its
/// list, and its world height in metres. <paramref name="Flat"/> lays the sprite on the tile surface
/// instead of billboarding it (flower patches).</summary>
public readonly record struct DecorDef(string Texture, float Weight, float Height, bool Flat = false, bool Bones = false, bool Dense = false);

/// <summary>The two scatter lists <see cref="TileDecor"/> draws from: one for ordinary ground, one
/// for difficult terrain, where the denser scrub is what makes the movement penalty visible.</summary>
public sealed record DecorSet
{
    public required DecorDef[] Ground { get; init; }

    public required DecorDef[] Difficult { get; init; }

    /// <summary>What floats on deep water and what grows in the shallows; empty for bare water.</summary>
    public DecorDef[] Deep { get; init; } = [];
    public DecorDef[] Shallow { get; init; } = [];
}

/// <summary>
/// Everything <see cref="Backdrop"/> needs to dress the space AROUND one biome's battle map: which
/// optional scenery elements to build and how the halo grows. Sky, fog and light live in the
/// biome's look scene (<c>scenes/looks/</c>), picked on <see cref="TerrainStage.Looks"/>. Engine-free
/// by design, exactly like <see cref="MapThemeDefinition"/> — colours are plain sRGB
/// <see cref="MapColor"/> values converted to <c>Godot.Color</c> only inside the backdrop node.
///
/// Keyed by the same <c>BiomeId</c> string the map theme uses, so a biome's terrain palette and its
/// atmosphere are joined by one id. Adding a biome's backdrop = one new entry in
/// <see cref="BackdropThemes"/>; the structural node code never changes.
/// </summary>
public sealed record BackdropThemeDefinition
{
    /// <summary>Registry id of the biome this backdrop dresses ("forest", "sewer"), or "default".</summary>
    public required string BiomeId { get; init; }

    // ── Optional scenery flags ──

    /// <summary>Build the matte ground surround the generated halo runs out onto.</summary>
    public bool HasGroundPlane { get; init; }

    /// <summary>Colour of the ground surround. Author it as the biome's own walkable ground,
    /// slightly dimmed, so the halo rim and the surround read as one surface into the fog.</summary>
    public MapColor GroundPlaneColor { get; init; }

    /// <summary>Optional drifting particles over the board.</summary>
    public BackdropParticleKind Particles { get; init; } = BackdropParticleKind.None;

    /// <summary>Mote colour; alpha is the mote opacity.</summary>
    public MapColor MoteColor { get; init; }
    public int MoteCount { get; init; } = 12;

    /// <summary>How much brighter than the ground behind it a mote is, 1 for no more. Above 1 it takes the place of
    /// <see cref="MoteColor"/>, and no mote shows over black.</summary>
    public float MoteGain { get; init; } = 1f;
    public float OutskirtsMistOpacity { get; init; }
    public MapColor OutskirtsMistColor { get; init; }

    /// <summary>Height of the lower mist shelf above the ground plane, metres.</summary>
    public float OutskirtsMistHeight { get; init; } = 1.3f;

    /// <summary>Height of the upper shelf above the lower one, metres.</summary>
    public float OutskirtsMistSpacing { get; init; } = 1.7f;

    // ── Generated skirt (the halo of synthesized tiles around the board) ──

    /// <summary>How the terrain OUTSIDE the board is grown: how wide the halo is, how its hills
    /// swell and settle, what continues outward from the board edge. Read by
    /// <see cref="SkirtLayout"/>, which returns a layout the ordinary mesh builder renders.</summary>
    public required SkirtStyle Skirt { get; init; }

    /// <summary>The sprite set <see cref="TileDecor"/> scatters over the walkable tiles (grass tufts,
    /// stones, flowers as HD-2D billboards), or null for bare tiles.</summary>
    public DecorSet? Decor { get; init; }

    /// <summary>Open-ground decor chance as a multiple of <see cref="TileDecor"/>'s base scatter.</summary>
    public float DecorDensity { get; init; } = 1f;

    /// <summary>The decor grows in clumps of one or two kinds with bare ground between, not evenly.</summary>
    public bool DecorInClumps { get; init; }

    /// <summary>Scatter <see cref="Decor"/> on bare stone too, for a biome whose ground is rock.</summary>
    public bool DecorOnStone { get; init; }

    /// <summary>What stands on a square that holds a room feature, or null for a biome without authored rooms.</summary>
    public IReadOnlyDictionary<SquareFeature, FeatureLook>? Features { get; init; }

    /// <summary>The decor and feature props take the scene's light, for a biome that is dark between its lights.</summary>
    public bool LitProps { get; init; }

    /// <summary>True when this biome's Wall tiles are TREES: the renderer flattens them to their
    /// ground elevation and stands a billboard tree prop on each (<see cref="TreeWalls"/>), instead
    /// of drawing the raised terrain block a stone pillar or vault wall wants. Gameplay never sees
    /// the difference — the tile keeps its Wall role and still blocks movement and sight.</summary>
    public bool WallsAreTrees { get; init; }

    /// <summary>The ground of an exit nobody can use, under the props of <see cref="ClosedExits"/>, or null for the room's own.</summary>
    public SurfaceType? ClosedGround { get; init; }

    /// <summary>True when the camera cuts walls down to a stub wherever open floor lies behind
    /// them (<see cref="CutawayMap"/>), so a full-height wall never hides a unit.</summary>
    public bool Cutaway { get; init; }

    /// <summary>Brightness of a cut wall's stone cap against the theme's wall tint.</summary>
    public float CutawayCapShade { get; init; } = 1f;
}

/// <summary>
/// The authored backdrop entries, one per biome id plus the neutral default the flat dev board and
/// any unknown biome fall back to. <see cref="BiomeThemes"/> joins these to the terrain palettes in
/// <see cref="MapThemes"/> and owns the lookup; this class is only the content plus the
/// <see cref="Get"/> shorthand old callers still use.
///
/// A colour a biome shares with its own terrain — the ground surround the generated halo runs out
/// onto — is READ from <see cref="MapThemes"/> here rather than copied by hand, so the ground past
/// the fog line can never drift away from the ground inside the board.
/// </summary>
public static class BackdropThemes
{
    /// <summary>Woodland tile dressing, shared by combat boards, crawl glades and trails: tufts,
    /// stones, flowers and mushrooms on open ground; tall grass and low bushes on difficult
    /// terrain. Open ground never grows a bush, so a bush always means the tile costs extra
    /// movement. forest/bush_small.png is a post, not a bush; it is left out.</summary>
    private static readonly DecorSet ForestDecor = new()
    {
        Ground = new DecorDef[]
        {
            new("forest/grass_mid_a.png", 6f, 0.42f),
            new("forest/grass_mid_b.png", 6f, 0.42f),
            new("forest/grass_low_a.png", 5f, 0.38f),
            new("forest/grass_low_b.png", 5f, 0.38f),
            new("forest/grass_tall_a.png", 3f, 0.55f),
            new("forest/grass_tall_b.png", 3f, 0.55f),
            new("forest/stone_flat.png", 2f, 0.16f),
            new("forest/stone_small.png", 2f, 0.13f),
            new("forest/stone_tall.png", 0.8f, 0.32f),
            new("forest/fireweed_a.png", 1.2f, 0.50f),
            new("forest/fireweed_b.png", 1.2f, 0.50f),
            new("forest/mushroom.png", 1.6f, 0.25f),
            new("forest/flowers_mixed.png", 2f, 0.66f, Flat: true),
            new("forest/flowers_red.png", 1.2f, 0.66f, Flat: true),
            new("forest/flowers_orange.png", 1.2f, 0.66f, Flat: true),
        },
        Difficult = new DecorDef[]
        {
            new("forest/grass_tall_a.png", 6f, 0.60f),
            new("forest/grass_tall_b.png", 6f, 0.60f),
            new("forest/grass_mid_a.png", 2f, 0.45f),
            new("forest/grass_mid_b.png", 2f, 0.45f),
            new("forest/fireweed_a.png", 1.5f, 0.52f),
            new("forest/fireweed_b.png", 1.5f, 0.52f),
            new("trees/tree_bush.png", 5f, 0.55f, Dense: true),
        },
    };

    /// <summary>
    /// Neutral dusk-slate backdrop: used for the flat checker board and as the fallback for a biome
    /// with no entry. Deliberately close to the old void colour so pre-backdrop scenes read the same,
    /// just grounded — soft gradient, light haze, no scenery beyond the ground plane.
    /// </summary>
    public static readonly BackdropThemeDefinition Default = new()
    {
        BiomeId = "default",
        HasGroundPlane = true,
        GroundPlaneColor = new(0.145f, 0.155f, 0.190f),
        Skirt = new SkirtStyle
        {
            HillAmplitudeElevations = 1.5f,
            RiverMeander = 1.5f,
        },
    };

    /// <summary>
    /// Damp woodland dusk: cool sky, subdued light, hills and thickening woodland from the
    /// arena edge to the fog line, drifting motes. Every green here is a kin of
    /// <see cref="Ungilded.Data.MapThemes.Forest"/>'s grass top — the ground surround takes that colour
    /// directly and only dims it, so the playable field stays the brightest surface and the fog does
    /// the distance dimming.
    /// </summary>
    public static readonly BackdropThemeDefinition Forest = new()
    {
        BiomeId = "forest",
        HasGroundPlane = true,
        GroundPlaneColor = Shade(MapThemes.Forest, SurfaceType.Grass, 0.38f),
        Particles = BackdropParticleKind.Motes,
        MoteColor = new(0.76f, 0.87f, 0.73f, 0.24f),
        MoteCount = 32,
        // No mist shelves: the look scene's halo shading does the falloff, and the shelves cut
        // the dark halo trees into slabs.
        OutskirtsMistOpacity = 0f,
        OutskirtsMistColor = new(0.48f, 0.57f, 0.53f),
        Decor = ForestDecor,
        DecorDensity = 1.8f,
        Features = RoomBackdrops.Forest,
        WallsAreTrees = true,
        // Surfaces mirror the forest biome's own defaults (Grass / Dirt / Dirt), so a synthesized
        // patch outside the board is made of the same material as one inside it.
        Skirt = new SkirtStyle
        {
            HillAmplitudeElevations = 3f,
            HillFrequency = 9f,
            DifficultPatchChance = 0.35f,
            TreeDensityNear = 0.02f,
            TreeDensityFar = 0.22f,
            RiverMeander = 2.5f,
            GroundSurface = SurfaceType.Grass,
            DifficultSurface = SurfaceType.Dirt,
            WallSurface = SurfaceType.Dirt,
        },
    };

    /// <summary>Open farmland under a clear sky: long grass, few trees near the board, hedges and copses past it.</summary>
    public static readonly BackdropThemeDefinition Farm = Forest with
    {
        BiomeId = "farm",
        GroundPlaneColor = Shade(MapThemes.Farm, SurfaceType.Grass, 0.7f),
        MoteColor = new(1f, 0.96f, 0.76f, 0.22f),
        MoteCount = 22,
        DecorDensity = 2.2f,
        DecorInClumps = true,
        Skirt = Forest.Skirt with { HillAmplitudeElevations = 2f, DifficultPatchChance = 0.2f, TreeDensityNear = 0.05f, TreeDensityFar = 0.09f, ThicketTiles = 5f, TreeLineRing = 8, LevelRings = 4, WallSurface = SurfaceType.Grass },
    };

    /// <summary>
    /// Undercity drain: no sky to see. A generated board gets one uniform mass of masonry two tiles
    /// back from it, cut only by culverts where a channel leaves; an authored board brings its own
    /// halo (<see cref="HaloPlan"/>). The look scene darkens the halo toward black and a low mist
    /// shelf lies over the wall tops. The camera cuts every wall with open floor behind it.
    /// Torches, pipes, clutter and drips come from the look's <c>SewerDressing</c>, not from this
    /// table.
    /// </summary>
    public static readonly BackdropThemeDefinition Sewer = new()
    {
        BiomeId = "sewer",
        HasGroundPlane = true,
        Cutaway = true,
        // Nothing lies past the vault mass: the surround is the dark the halo fades into.
        GroundPlaneColor = new(0.03f, 0.035f, 0.04f),
        OutskirtsMistOpacity = 0.3f,
        OutskirtsMistColor = new(0.16f, 0.2f, 0.19f),
        // Just over the wall top (the sewer's WallHeight, 2 m), so the shelf hazes the mass and
        // never slices the wall faces.
        OutskirtsMistHeight = 2.15f,
        OutskirtsMistSpacing = 1.2f,
        LitProps = true,
        Features = RoomBackdrops.Sewer,
        // Surfaces mirror the sewer biome's defaults (Stone / Mud / Stone).
        Skirt = new SkirtStyle
        {
            Margin = SkirtStyle.MinMargin,
            HillAmplitudeElevations = 0f,
            WallRings = 2,
            WalkwayRings = 2,
            CulvertMaxWidth = 2,
            RiverMeander = 0f,
            GroundSurface = SurfaceType.Stone,
            DifficultSurface = SurfaceType.Mud,
            WallSurface = SurfaceType.Stone,
        },
    };

    /// <summary>Every authored backdrop by biome id (the default is the fallback, not an entry).
    /// <see cref="BiomeThemes"/> reads this table; scene code reads <see cref="Get"/>.</summary>
    public static readonly IReadOnlyDictionary<string, BackdropThemeDefinition> Authored =
        new Dictionary<string, BackdropThemeDefinition>
        {
            [Forest.BiomeId] = Forest,
            [Sewer.BiomeId] = Sewer,
            [Farm.BiomeId] = Farm,
            [FarmBackdrops.Barn.BiomeId] = FarmBackdrops.Barn,
            [FarmBackdrops.Cellar.BiomeId] = FarmBackdrops.Cellar,
            [RoomBackdrops.Cave.BiomeId] = RoomBackdrops.Cave,
            [RoomBackdrops.Snow.BiomeId] = RoomBackdrops.Snow,
            [RoomBackdrops.Crypt.BiomeId] = RoomBackdrops.Crypt,
            [RoomBackdrops.Swamp.BiomeId] = RoomBackdrops.Swamp,
            [RoomBackdrops.Desert.BiomeId] = RoomBackdrops.Desert,
            [RoomBackdrops.Tomb.BiomeId] = RoomBackdrops.Tomb,
            [WardTheme.Ward.BiomeId] = WardBackdrop.Ward,
        };

    /// <summary>
    /// Backdrop for a biome id; null or unknown ids get <see cref="Default"/>. Shorthand for
    /// <c>BiomeThemes.Get(id).Backdrop</c> — the one registry does the lookup.
    /// </summary>
    public static BackdropThemeDefinition Get(string? biomeId) => BiomeThemes.Get(biomeId).Backdrop;

    /// <summary>A terrain top colour scaled toward black. The ground surround is the biome's own
    /// ground continuing past the halo, so it starts from that ground's colour and only dims.</summary>
    private static MapColor Shade(MapThemeDefinition terrain, SurfaceType surface, float factor)
    {
        var c = terrain.TopColor(surface);
        return new(c.R * factor, c.G * factor, c.B * factor);
    }
}
