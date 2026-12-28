using System.Collections.Generic;
using PF2e.MapGen;
using Ungilded.Data;

namespace Ungilded.Terrain;

/// <summary>What stands on the squares that hold one <see cref="SquareFeature"/>. Each square gets one of
/// <see cref="Pieces"/> near its middle; <see cref="ScatterChance"/> adds one of <see cref="Scatter"/> beside it.</summary>
public sealed record FeatureLook
{
    public required DecorDef[] Pieces { get; init; }
    public DecorDef[] Scatter { get; init; } = [];
    public float ScatterChance { get; init; }
    /// <summary>How far from the middle of the square a piece may stand, in tiles.</summary>
    public float Jitter { get; init; } = 0.06f;
}

/// <summary>The backdrops of the themes made of authored rooms, and what the features of a room look like in every theme.</summary>
public static class RoomBackdrops
{
    private static readonly FeatureLook Webs = new()
    {
        Pieces = [new("rooms/web.png", 1f, 1.05f, Flat: true)],
        Scatter = [new("rooms/web_tuft.png", 2f, 0.32f), new("rooms/web_strand.png", 1f, 1.3f)],
        ScatterChance = 0.55f,
    };

    private static readonly FeatureLook Refuse = new()
    {
        Pieces = [new("rooms/refuse_crate.png", 2f, 0.95f), new("rooms/sacks.png", 2f, 0.62f), new("sewer/rubble_pile.png", 2f, 0.6f),
            new("rooms/barrel_broken.png", 1f, 0.8f)],
        Scatter = [new("rooms/sack_split.png", 2f, 0.42f), new("sewer/stones.png", 1f, 0.36f)],
        ScatterChance = 0.7f,
        Jitter = 0.16f,
    };

    private static readonly FeatureLook Rocks = new()
    {
        Pieces = [new("cave/boulder_a.png", 2f, 0.85f), new("cave/boulder_b.png", 2f, 0.85f), new("cave/rock_heap.png", 2f, 1f),
            new("cave/spire_a.png", 1f, 1.45f), new("cave/spire_b.png", 1f, 1.4f), new("cave/spire_c.png", 1f, 1.45f)],
    };

    private static readonly FeatureLook Crystals = new() { Pieces = [new("cave/crystals.png", 1f, 1.5f)] };

    private static readonly FeatureLook OldColumns = new()
    {
        Pieces = [new("forest/column.png", 2f, 2.3f), new("forest/column_broken.png", 1f, 1.55f)],
        Jitter = 0f,
    };

    public static readonly IReadOnlyDictionary<SquareFeature, FeatureLook> Forest = With(new FeatureLook
    {
        Pieces = [new("cave/boulder_a.png", 1f, 0.85f), new("cave/boulder_b.png", 1f, 0.85f), new("cave/rock_heap.png", 1f, 1f)],
    }, OldColumns);

    public static readonly IReadOnlyDictionary<SquareFeature, FeatureLook> Sewer = With(new FeatureLook
    {
        Pieces = [new("rooms/crate.png", 2f, 1f), new("rooms/crate_turned.png", 2f, 1.15f), new("rooms/barrel.png", 2f, 1f)],
    }, new FeatureLook { Pieces = [new("rooms/barrel_stack.png", 1f, 1.15f)], Jitter = 0f });

    /// <summary>A cavern: no sky, one mass of rock round the room, passages running on from its exits.</summary>
    public static readonly BackdropThemeDefinition Cave = new()
    {
        BiomeId = "cave",
        HasGroundPlane = true,
        Cutaway = true,
        GroundPlaneColor = new(0.03f, 0.028f, 0.026f),
        Particles = BackdropParticleKind.Motes,
        MoteColor = new(0.85f, 0.8f, 0.68f, 0.18f),
        MoteCount = 22,
        LitProps = true,
        Features = With(Rocks, Crystals),
        DecorOnStone = true,
        DecorDensity = 0.7f,
        Decor = new DecorSet
        {
            Ground = [new("cave/pebble.png", 4f, 0.2f), new("cave/slab_a.png", 1f, 0.3f), new("forest/mushroom.png", 0.6f, 0.24f)],
            Difficult = [new("cave/slab_a.png", 2f, 0.42f), new("cave/slab_b.png", 2f, 0.42f), new("cave/pebble.png", 2f, 0.26f)],
        },
        Skirt = new SkirtStyle
        {
            Margin = SkirtStyle.MinMargin,
            HillAmplitudeElevations = 0f,
            WallRings = 2,
            RiverMeander = 0f,
            GroundSurface = SurfaceType.Stone,
            DifficultSurface = SurfaceType.Stone,
            WallSurface = SurfaceType.Stone,
        },
    };

    /// <summary>Open snow under a pale sky, with pines thickening away from the board.</summary>
    public static readonly BackdropThemeDefinition Snow = new()
    {
        BiomeId = "snow",
        HasGroundPlane = true,
        GroundPlaneColor = new(0.34f, 0.39f, 0.45f),
        WallsAreTrees = true,
        DecorDensity = 0.5f,
        Features = With(new FeatureLook
        {
            Pieces = [new("snow/rock_a.png", 2f, 0.95f), new("snow/rock_b.png", 2f, 1.15f), new("snow/rock_c.png", 1f, 1f)],
        }, new FeatureLook { Pieces = [new("snow/rock_b.png", 1f, 1.4f)] }),
        Decor = new DecorSet
        {
            Ground = [new("snow/drift_a.png", 2f, 0.3f), new("snow/rock_low.png", 1f, 0.3f)],
            Difficult = [new("snow/drift_a.png", 2f, 0.44f), new("snow/drift_b.png", 2f, 0.6f), new("snow/drift_c.png", 2f, 0.44f)],
        },
        Skirt = new SkirtStyle
        {
            HillAmplitudeElevations = 3f,
            HillFrequency = 9f,
            DifficultPatchChance = 0.3f,
            TreeDensityNear = 0.02f,
            TreeDensityFar = 0.2f,
            RiverMeander = 2.5f,
            GroundSurface = SurfaceType.Snow,
            DifficultSurface = SurfaceType.Snow,
            WallSurface = SurfaceType.Snow,
        },
    };

    /// <summary>A vault under the ground: columns and coffins between walls of brick, bones on the slabs.</summary>
    public static readonly BackdropThemeDefinition Crypt = new()
    {
        BiomeId = "crypt",
        HasGroundPlane = true,
        Cutaway = true,
        GroundPlaneColor = new(0.028f, 0.028f, 0.032f),
        Particles = BackdropParticleKind.Motes,
        MoteColor = new(0.75f, 0.78f, 0.9f, 0.16f),
        MoteCount = 18,
        LitProps = true,
        Features = With(new FeatureLook
        {
            Pieces = [new("crypt/coffin.png", 4f, 1.55f), new("crypt/coffin_open.png", 2f, 0.95f), new("crypt/coffin_broken.png", 1f, 0.9f),
                new("crypt/urns.png", 2f, 0.8f)],
            Jitter = 0f,
        }, new FeatureLook { Pieces = [new("crypt/column.png", 3f, 2.2f), new("crypt/column_broken.png", 1f, 1.9f)], Jitter = 0f }),
        DecorOnStone = true,
        DecorDensity = 0.35f,
        Decor = new DecorSet
        {
            Ground = [new("sewer/skull.png", 1f, 0.24f, Bones: true), new("sewer/skull_ribs.png", 1f, 0.3f, Bones: true), new("sewer/block_small.png", 2f, 0.2f)],
            Difficult = [new("sewer/skull_pile.png", 2f, 0.36f, Bones: true), new("sewer/skull_ribs.png", 2f, 0.32f, Bones: true), new("sewer/rubble_pile.png", 2f, 0.4f)],
        },
        Skirt = Cave.Skirt,
    };

    /// <summary>Open marsh in a green haze: willows and dead trees, reeds in the shallows, lilies on the deep water.</summary>
    public static readonly BackdropThemeDefinition Swamp = new()
    {
        BiomeId = "swamp",
        HasGroundPlane = true,
        GroundPlaneColor = new(0.09f, 0.13f, 0.08f),
        WallsAreTrees = true,
        ClosedGround = SurfaceType.Mud,
        Particles = BackdropParticleKind.Motes,
        MoteColor = new(0.72f, 0.95f, 0.45f, 0.3f),
        MoteCount = 30,
        DecorDensity = 1.5f,
        Features = With(new FeatureLook
        {
            Pieces = [new("swamp/rock.png", 2f, 0.95f), new("swamp/log.png", 2f, 0.95f), new("swamp/log_mossy.png", 2f, 0.95f), new("swamp/stump_low.png", 2f, 1.15f)],
        }, new FeatureLook { Pieces = [new("swamp/stump.png", 2f, 2f), new("swamp/spire.png", 1f, 2f)], Jitter = 0f }),
        Decor = new DecorSet
        {
            Ground = [new("swamp/fern_a.png", 2f, 0.4f), new("swamp/fern_b.png", 2f, 0.38f), new("swamp/sprout.png", 3f, 0.18f), new("swamp/reed.png", 2f, 0.55f),
                new("swamp/shrooms.png", 1.5f, 0.42f), new("swamp/shrooms_grey.png", 0.8f, 0.5f), new("swamp/glow_shroom.png", 0.5f, 0.5f)],
            Difficult = [new("swamp/reed_bed.png", 5f, 0.95f), new("swamp/reeds_a.png", 1f, 0.85f), new("swamp/fern_a.png", 0.6f, 0.42f)],
            Deep = [new("swamp/lilies.png", 2f, 0.62f, Flat: true), new("swamp/lily_big.png", 1f, 0.42f, Flat: true)],
            Shallow = [new("swamp/reeds_a.png", 2f, 0.85f), new("swamp/reeds_b.png", 2f, 0.8f), new("swamp/lilies.png", 2f, 0.6f, Flat: true)],
        },
        Skirt = new SkirtStyle
        {
            HillAmplitudeElevations = 1f,
            HillFrequency = 9f,
            DifficultPatchChance = 0.4f,
            TreeDensityNear = 0.02f,
            TreeDensityFar = 0.16f,
            RiverMeander = 2.5f,
            BankRings = 8,
            GroundSurface = SurfaceType.Grass,
            DifficultSurface = SurfaceType.Mud,
            WallSurface = SurfaceType.Grass,
        },
    };

    /// <summary>Dunes under a hard sun: rock, dry trees and cactus, and palms where a room has water.</summary>
    public static readonly BackdropThemeDefinition Desert = new()
    {
        BiomeId = "desert",
        HasGroundPlane = true,
        GroundPlaneColor = new(0.36f, 0.29f, 0.19f),
        WallsAreTrees = true,
        Particles = BackdropParticleKind.Motes,
        MoteColor = new(1f, 0.9f, 0.68f, 0.3f),
        MoteCount = 26,
        DecorDensity = 0.5f,
        Features = With(new FeatureLook { Pieces = [new("desert/rock_a.png", 2f, 0.95f), new("desert/rock_b.png", 2f, 0.8f), new("desert/barrel_cactus.png", 1f, 1.05f)] },
            new FeatureLook { Pieces = [new("trees/desert_crag.png", 1f, 2.3f)], Jitter = 0f }),
        Decor = new DecorSet
        {
            Ground = [new("desert/stone_a.png", 3f, 0.34f), new("desert/stone_b.png", 3f, 0.24f), new("desert/agave.png", 1.2f, 0.5f), new("desert/barrel_cactus_low.png", 0.7f, 0.45f),
                new("desert/bones_a.png", 0.5f, 0.5f, Flat: true)],
            Difficult = [new("desert/stone_a.png", 3f, 0.4f), new("desert/rock_b.png", 1f, 0.5f), new("desert/agave.png", 2f, 0.6f)],
        },
        Skirt = new SkirtStyle
        {
            HillAmplitudeElevations = 2f,
            HillFrequency = 9f,
            DifficultPatchChance = 0.15f,
            TreeDensityNear = 0.01f,
            TreeDensityFar = 0.05f,
            RiverMeander = 2.5f,
            GroundSurface = SurfaceType.Sand,
            DifficultSurface = SurfaceType.Sand,
            WallSurface = SurfaceType.Sand,
        },
    };

    private static readonly FeatureLook SandColumns = new() { Pieces = [new("tomb/column_sand.png", 1f, 3.3f)], Jitter = 0f };

    /// <summary>The halls under a pyramid: painted columns and stone guards on warm sandstone.</summary>
    public static readonly BackdropThemeDefinition Tomb = new()
    {
        BiomeId = "tomb",
        HasGroundPlane = true,
        Cutaway = true,
        GroundPlaneColor = new(0.036f, 0.028f, 0.02f),
        Particles = BackdropParticleKind.Motes,
        MoteColor = new(1f, 0.86f, 0.6f, 0.24f),
        MoteCount = 26,
        LitProps = true,
        Features = With(new FeatureLook { Pieces = [new("desert/jar_red.png", 2f, 0.85f), new("desert/jars_low.png", 2f, 1.05f), new("tomb/jar_broken.png", 1f, 0.75f)] }, SandColumns),
        DecorOnStone = true,
        DecorDensity = 0.3f,
        Decor = new DecorSet
        {
            Ground = [new("desert/stone_b.png", 2f, 0.2f), new("desert/bones_a.png", 0.6f, 0.45f, Flat: true, Bones: true)],
            Difficult = [new("desert/stone_a.png", 3f, 0.34f), new("desert/bones_a.png", 1f, 0.6f, Flat: true, Bones: true), new("desert/bones_b.png", 1f, 0.8f, Flat: true, Bones: true)],
        },
        Skirt = Cave.Skirt with { DifficultSurface = SurfaceType.Sand },
    };

    private static readonly FeatureLook RuinedStone = new()
    {
        Pieces = [new("swamp/rubble.png", 2f, 1f), new("swamp/block_mossy.png", 1f, 0.95f)],
    };

    /// <summary>The features one room dresses in its own way, by room id. Any other feature looks as it does in the room's theme.</summary>
    private static readonly Dictionary<string, Dictionary<SquareFeature, FeatureLook>> OwnLooks = new()
    {
        ["snowbound_camp"] = new()
        {
            [SquareFeature.Object] = new()
            {
                Pieces = [new("snow/crate.png", 2f, 1.25f), new("snow/crate_low.png", 2f, 0.95f), new("snow/barrels.png", 2f, 1.15f),
                    new("snow/barrel.png", 1f, 0.95f), new("snow/woodpile.png", 2f, 0.85f)],
            },
            [SquareFeature.Tall] = new() { Pieces = [new("snow/wagon.png", 1f, 1.5f)], Jitter = 0f },
        },
        ["beast_den"] = new()
        {
            [SquareFeature.Object] = new()
            {
                Pieces = [new("forest/log.png", 3f, 0.65f), new("forest/log_fallen.png", 2f, 1f), new("forest/stump.png", 2f, 1.05f),
                    new("forest/rock_mossy.png", 2f, 0.95f)],
                Scatter = [new("sewer/skull_ribs.png", 1f, 0.32f), new("sewer/skull.png", 1f, 0.24f)],
                ScatterChance = 0.6f,
            },
        },
        ["mine"] = new()
        {
            [SquareFeature.Object] = new()
            {
                Pieces = [new("cave/mine_cart.png", 2f, 1f), new("cave/fallen_beam.png", 2f, 0.95f), new("cave/boulder_b.png", 1f, 0.85f)],
            },
        },
        ["rope_bridge"] = new() { [SquareFeature.Tall] = new() { Pieces = [new("cave/bridge_post.png", 1f, 1.1f)], Jitter = 0f } },
        ["crypt_stair"] = new() { [SquareFeature.Object] = new() { Pieces = [new("crypt/statue_left.png", 1f, 2.1f), new("crypt/statue_right.png", 1f, 2.1f)], Jitter = 0f } },
        ["sealed_tomb"] = new()
        {
            [SquareFeature.Object] = new() { Pieces = [new("crypt/statue_left.png", 1f, 2.1f), new("crypt/statue_right.png", 1f, 2.1f)], Jitter = 0f },
            [SquareFeature.Tall] = new() { Pieces = [new("crypt/coffin_great.png", 1f, 1.05f)], Jitter = 0f },
        },
        ["causeway"] = new() { [SquareFeature.Tall] = new() { Pieces = [new("swamp/statue_knight.png", 1f, 2.6f)], Jitter = 0f } },
        ["sunken_ruin"] = new()
        {
            [SquareFeature.Object] = RuinedStone,
            [SquareFeature.Tall] = new() { Pieces = [new("swamp/wall_stub.png", 2f, 1.5f), new("swamp/statue_knight.png", 1f, 2.6f)], Jitter = 0f },
        },
        ["stilt_house"] = new()
        {
            [SquareFeature.Object] = new()
            {
                Pieces = [new("swamp/crate.png", 2f, 1f), new("swamp/barrel.png", 2f, 0.9f), new("swamp/cauldron.png", 1f, 1.1f)],
            },
            [SquareFeature.Tall] = new() { Pieces = [new("swamp/house.png", 1f, 6.2f)], Jitter = 0f },
        },
        ["mud_island"] = new()
        {
            [SquareFeature.Object] = new()
            {
                Pieces = [new("swamp/log_branched.png", 2f, 1.2f), new("swamp/log.png", 1f, 0.95f), new("swamp/skull_poles.png", 2f, 1.1f)],
                Scatter = [new("sewer/skull_ribs.png", 1f, 0.32f), new("sewer/skull.png", 1f, 0.24f)],
                ScatterChance = 0.7f,
            },
            [SquareFeature.Tall] = new() { Pieces = [new("swamp/skeleton_pole.png", 1f, 1.7f)], Jitter = 0f },
        },
        ["ossuary"] = new()
        {
            [SquareFeature.Object] = new() { Pieces = [new("crypt/bone_shelf.png", 4f, 1.7f), new("crypt/urns.png", 1f, 0.8f)], Jitter = 0f },
            [SquareFeature.Tall] = new()
            {
                Pieces = [new("crypt/bone_mound_a.png", 1f, 1.5f), new("crypt/bone_mound_b.png", 1f, 1.4f), new("crypt/bone_mound_c.png", 1f, 1.6f)],
            },
        },
        ["flooded_crypt"] = new()
        {
            [SquareFeature.Object] = new()
            {
                Pieces = [new("crypt/coffin_great.png", 3f, 1.05f), new("crypt/coffin_open.png", 2f, 1.05f), new("crypt/coffin_broken.png", 1f, 1.1f)],
                Jitter = 0f,
            },
        },
        ["woodcutters_yard"] = new()
        {
            [SquareFeature.Object] = new()
            {
                Pieces = [new("forest/stump.png", 2f, 1.05f), new("forest/sawn_log.png", 2f, 0.7f), new("forest/firewood.png", 2f, 0.85f),
                    new("forest/logs_upright.png", 1f, 0.95f)],
            },
            [SquareFeature.Tall] = new()
            {
                Pieces = [new("forest/log_stack.png", 4f, 0.95f), new("forest/log_rack.png", 1.5f, 1.2f), new("forest/cart.png", 0.7f, 1.5f)],
                Jitter = 0f,
            },
        },
        ["old_graveyard"] = new()
        {
            [SquareFeature.Object] = new()
            {
                Pieces = [new("forest/headstone.png", 4f, 1.05f), new("forest/headstone_low.png", 2f, 0.62f), new("forest/grave_cross_tied.png", 2f, 1.2f),
                    new("forest/grave_cross.png", 1f, 1.25f)],
                Jitter = 0.04f,
            },
            [SquareFeature.Tall] = new() { Pieces = [new("forest/mausoleum.png", 1f, 5.2f)], Jitter = 0f },
        },
        ["caravan_stop"] = new()
        {
            [SquareFeature.Object] = new()
            {
                Pieces = [new("desert/jars.png", 2f, 1.35f), new("desert/crate_cloth.png", 2f, 0.95f), new("desert/crate_oranges.png", 1f, 0.95f), new("desert/crate_melons.png", 1f, 0.95f),
                    new("desert/barrel.png", 1f, 1.05f), new("desert/jar_green.png", 2f, 0.9f), new("desert/amphorae.png", 2f, 0.8f)],
            },
            [SquareFeature.Tall] = new()
            {
                Pieces = [new("desert/stall_a.png", 1f, 3f), new("desert/stall_b.png", 1f, 3f), new("desert/stall_c.png", 1f, 3f), new("desert/stall_d.png", 1f, 3f)],
                Jitter = 0f,
            },
        },
        ["throne_hall"] = new() { [SquareFeature.Tall] = new() { Pieces = [new("tomb/column_teal.png", 1f, 3.3f)], Jitter = 0f } },
        ["dead_end"] = new()
        {
            [SquareFeature.Object] = new()
            {
                Pieces = [new("tomb/gold_jars.png", 2f, 1.15f), new("tomb/gold_jar.png", 1f, 0.8f), new("desert/jars_low.png", 2f, 1.05f), new("tomb/jar_broken.png", 1f, 0.75f)],
            },
        },
        ["embalming_hall"] = new()
        {
            [SquareFeature.Object] = new()
            {
                Pieces = [new("tomb/gold_jars.png", 1f, 1.15f), new("desert/jars.png", 2f, 1.35f), new("desert/jars_low.png", 2f, 1.05f), new("desert/amphorae.png", 1f, 0.8f)],
            },
            [SquareFeature.Tall] = new() { Pieces = [new("tomb/embalming_table.png", 1f, 1.1f)], Jitter = 0f },
        },
        ["collapsed_gallery"] = new()
        {
            [SquareFeature.Object] = new() { Pieces = [new("tomb/rubble.png", 1f, 0.85f)], Scatter = [new("desert/stone_a.png", 1f, 0.34f)], ScatterChance = 0.6f },
        },
        ["catacombs"] = new()
        {
            [SquareFeature.Object] = new()
            {
                Pieces = [new("crypt/bone_shelf.png", 3f, 1.7f), new("crypt/urns.png", 2f, 0.8f), new("crypt/coffin_open.png", 1f, 0.95f)],
                Jitter = 0f,
            },
        },
    };

    /// <summary>Single squares with a prop of their own, by room id, column and row of its picture (row 0 is the front). These rooms never come out mirrored, and these props never flip.</summary>
    private static readonly Dictionary<(string Room, int X, int Row), DecorDef> OwnSquares = new()
    {
        [("caravan_stop", 12, 8)] = new("desert/well.png", 1f, 2.05f),
        [("caravan_stop", 4, 5)] = new("desert/hay_cart.png", 1f, 1.8f),
        [("caravan_stop", 20, 11)] = new("desert/cart.png", 1f, 1.7f),
        [("pyramid_gate", 9, 3)] = new("desert/obelisk.png", 1f, 3.5f),
        [("pyramid_gate", 9, 12)] = new("desert/obelisk.png", 1f, 3.5f),
        [("pyramid_gate", 20, 4)] = new("tomb/king_seated.png", 1f, 3.6f),
        [("pyramid_gate", 20, 11)] = new("tomb/king_seated.png", 1f, 3.6f),
        [("throne_hall", 24, 8)] = new("tomb/throne_snake.png", 1f, 2.7f),
        [("throne_hall", 25, 5)] = new("tomb/gold_guard_left.png", 1f, 3.2f),
        [("throne_hall", 25, 11)] = new("tomb/gold_guard_right.png", 1f, 3.2f),
        [("throne_hall", 6, 15)] = new("tomb/basin_teal.png", 1f, 2.1f),
        [("throne_hall", 14, 15)] = new("tomb/basin_teal.png", 1f, 2.1f),
        [("dead_end", 23, 7)] = new("tomb/coffin_gold.png", 1f, 2.2f),
        [("dead_end", 5, 6)] = new("tomb/lion_guard_dark.png", 1f, 2.9f),
        [("dead_end", 9, 8)] = new("tomb/lion_guard_dark.png", 1f, 2.9f),
        [("dead_end", 4, 10)] = new("tomb/guard_broken.png", 1f, 2.7f),
        [("dead_end", 3, 14)] = new("tomb/guard_right.png", 1f, 3f),
        [("dead_end", 24, 3)] = new("tomb/lion_guard.png", 1f, 2.9f),
        [("dead_end", 24, 12)] = new("tomb/lion_guard.png", 1f, 2.9f),
        [("embalming_hall", 3, 19)] = new("tomb/coffin_gold.png", 1f, 2.2f),
        [("embalming_hall", 24, 19)] = new("tomb/coffin_gold.png", 1f, 2.2f),
        [("embalming_hall", 26, 4)] = new("tomb/basin_teal.png", 1f, 2.1f),
        [("embalming_hall", 1, 16)] = new("tomb/basin_teal.png", 1f, 2.1f),
        [("embalming_hall", 11, 16)] = new("tomb/guard_right.png", 1f, 3f),
        [("embalming_hall", 16, 16)] = new("tomb/guard_right.png", 1f, 3f),
        [("processional_crossing", 14, 8)] = new("desert/obelisk.png", 1f, 3.5f),
        [("processional_crossing", 10, 20)] = new("tomb/king_seated.png", 1f, 3.6f),
        [("processional_crossing", 18, 20)] = new("tomb/king_seated.png", 1f, 3.6f),
        [("processional_crossing", 9, 3)] = new("tomb/lion_guard.png", 1f, 2.9f),
        [("processional_crossing", 19, 3)] = new("tomb/lion_guard.png", 1f, 2.9f),
        [("processional_crossing", 9, 13)] = new("tomb/lion_guard.png", 1f, 2.9f),
        [("processional_crossing", 19, 13)] = new("tomb/lion_guard.png", 1f, 2.9f),
    };

    /// <summary>The prop of a square that has its own, or null.</summary>
    public static DecorDef? OwnSquare(string? roomId, int x, int row) => roomId != null && OwnSquares.TryGetValue((roomId, x, row), out var def) ? def : null;

    private static readonly DecorDef[] OasisPlants = [new("desert/grass_a.png", 2f, 0.5f), new("desert/grass_b.png", 2f, 0.7f), new("desert/grass_c.png", 2f, 0.65f), new("desert/red_flower.png", 0.6f, 0.8f)];

    /// <summary>Thick reeds that stand as walls between the paths of the reed maze.</summary>
    private static readonly DecorDef[] ReedWalls = [new("swamp/reed_wall.png", 1f, 1.4f)];

    /// <summary>Bones that lie knee deep on the rough ground of the ossuary.</summary>
    private static readonly DecorDef[] BoneHeaps = [new("crypt/bone_heap_a.png", 1f, 0.55f), new("crypt/bone_heap_b.png", 1f, 0.5f), new("crypt/bone_heap_c.png", 1f, 0.6f)];

    /// <summary>The plants a square of rough ground holds in place of the theme's, or null. <paramref name="toFront"/> counts
    /// squares from the front edge of the board, which keeps its low plants.</summary>
    public static DecorDef[]? Thicket(string? roomId, int toFront) => roomId switch
    {
        "reed_maze" when toFront >= 2 => ReedWalls,
        "ossuary" => BoneHeaps,
        "oasis" => OasisPlants,
        _ => null,
    };

    /// <summary>The lights one room has of its own, looks only: shafts of day through grates above, and patches of glowing fungus.</summary>
    public static (int Shafts, int Fungus)? LightsFor(string? roomId) => roomId switch
    {
        "long_drain" => (3, 5),
        "spillway" => (2, 4),
        "filter_beds" => (2, 4),
        "cistern" => (1, 3),
        "dump" => (2, 4),
        "junction" => (2, 3),
        "smugglers_den" => (1, 4),
        "squeeze" => (0, 5),
        "dig_site" => (0, 3),
        "mine" => (0, 4),
        "root_cellar" => (2, 0),
        "rope_bridge" => (0, 3),
        _ => null,
    };

    /// <summary>An authored room of the sewer. Its key light is as strong as on a board only the lantern lights: a look, no rules light.</summary>
    public static bool IsSewerRoom(string themeId, string? roomId) => roomId != null && themeId == "sewer";

    /// <summary>A room whose one-step rises are drawn as stone steps.</summary>
    public static bool HasSteps(string? roomId) => roomId is "crypt_stair" or "spillway" or "pyramid_gate" or "throne_hall" or "processional_crossing" or "flooded_crypt";

    /// <summary>A room whose tall posts carry ropes between them.</summary>
    public static bool HasRopes(string? roomId) => roomId == "rope_bridge";

    /// <summary>A room where water falls from one level to another: streaks and foam over the plain face of the water.</summary>
    public static bool HasFalls(string? roomId) => roomId == "spillway";

    /// <summary>How far the bare banks of an open room rise over the ground beside them, in steps of a height. Looks only.</summary>
    public static int BankRise(string? roomId) => roomId == "canyon_pass" ? 4 : 1;

    /// <summary>A room whose bridge is two felled trunks.</summary>
    public static bool HasLogBridge(string? roomId) => roomId == "frozen_river";

    /// <summary>A hall open to the day on its west side.</summary>
    public static bool IsOpenWest(string? roomId) => roomId is "cave_mouth" or "pyramid_gate";

    /// <summary>The halo of one room: its theme's, changed where the room asks for it.</summary>
    public static SkirtStyle SkirtFor(SkirtStyle theme, string? roomId) => roomId != null && FarmBackdrops.Rings.TryGetValue(roomId, out var ring) ? ring(theme)
        : IsOpenWest(roomId) ? theme with { OpenWest = true } : theme;

    /// <summary>The looks of a room's features: its own where it has them, otherwise <paramref name="theme"/>.</summary>
    public static IReadOnlyDictionary<SquareFeature, FeatureLook> LooksFor(IReadOnlyDictionary<SquareFeature, FeatureLook> theme, string? roomId)
    {
        if (roomId == null || !OwnLooks.TryGetValue(roomId, out var own)) return theme;
        var looks = new Dictionary<SquareFeature, FeatureLook>(theme);
        foreach (var (feature, look) in own) looks[feature] = look;
        return looks;
    }

    private static Dictionary<SquareFeature, FeatureLook> With(FeatureLook objects, FeatureLook tall) => new()
    {
        [SquareFeature.Object] = objects,
        [SquareFeature.Tall] = tall,
        [SquareFeature.Web] = Webs,
        [SquareFeature.Refuse] = Refuse,
    };
}
