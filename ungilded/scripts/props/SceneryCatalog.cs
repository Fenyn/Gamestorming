using System.Collections.Generic;
using Godot;

namespace Ungilded.Props;

/// <summary>A 3D model that stands in for one flat scenery sprite.</summary>
/// <param name="Meshes">Files under assets/models/scenery (or room_cuts, for scenery_room_cuts), without the ending; each place picks one.</param>
/// <param name="Height">The sprite height, metres, at which the model stands at its built size. A place that asks for another
/// height scales the model.</param>
/// <param name="Material">The material file under assets/models/scenery, without the ending. A season is another material.</param>
/// <param name="Shadow">False for grass and flowers.</param>
/// <param name="Turns">False for a model that must keep its front to the south.</param>
public sealed record SceneryModel(string[] Meshes, float Height, string Material = "scenery_summer", bool Shadow = false, bool Turns = true)
{
    /// <summary>Models built from bought sprites, which git hides.</summary>
    private const string HiddenMaterial = "scenery_room_cuts", HiddenFolder = "res://assets/models/room_cuts/";
    private const string OpenFolder = "res://assets/models/scenery/";

    private string Folder => Material == HiddenMaterial ? HiddenFolder : OpenFolder;
    public string MeshPath(float roll) => Folder + Meshes[(int)(roll * Meshes.Length) % Meshes.Length] + ".res";
    public string MaterialPath => Folder + Material + ".tres";
}

/// <summary>
/// Which model replaces which sprite, by the sprite's path under assets/sprites/decor. A sprite with no entry stays flat.
/// Scenery that stands on a blocked tile and rises over a fighter is a <see cref="TreeProp"/> with Models instead, so the
/// camera can fade it. assets/models/scenery/NOTES.md has the style rules.
/// </summary>
public static class SceneryCatalog
{
    private const string SpriteFolder = "res://assets/sprites/decor/";

    /// <summary>Models on, sprites off. Read as a map or a fight is built.</summary>
    public static bool On { get; set; } = true;

    private static readonly Dictionary<string, SceneryModel> Models = new()
    {
        ["forest/grass_mid_a.png"] = new(["grass_low_a", "grass_low_b"], 0.42f),
        ["forest/grass_mid_b.png"] = new(["grass_low_a", "grass_low_b"], 0.42f),
        ["forest/grass_low_a.png"] = new(["grass_low_a", "grass_low_b"], 0.38f),
        ["forest/grass_low_b.png"] = new(["grass_low_a", "grass_low_b"], 0.38f),
        ["forest/grass_tall_a.png"] = new(["grass_tall_a", "grass_tall_b"], 0.55f),
        ["forest/grass_tall_b.png"] = new(["grass_tall_a", "grass_tall_b"], 0.55f),
        ["forest/stone_flat.png"] = new(["pebble"], 0.16f, Shadow: true),
        ["forest/stone_small.png"] = new(["pebble"], 0.16f, Shadow: true),
        ["forest/stone_tall.png"] = new(["rock"], 0.32f, Shadow: true),
        ["forest/fireweed_a.png"] = new(["fireweed"], 0.55f),
        ["forest/fireweed_b.png"] = new(["fireweed"], 0.55f),
        ["forest/mushroom.png"] = new(["mushroom"], 0.25f),
        ["forest/flowers_mixed.png"] = new(["flowers_mixed"], 0.66f),
        ["forest/flowers_red.png"] = new(["flowers_red"], 0.66f),
        ["forest/flowers_orange.png"] = new(["flowers_red"], 0.66f),
        ["trees/tree_bush.png"] = new(["bush_low"], 0.55f, Shadow: true),
        ["cave/boulder_a.png"] = new(["boulder_a"], 0.85f, Shadow: true),
        ["cave/boulder_b.png"] = new(["boulder_b"], 0.85f, Shadow: true),
        ["cave/rock_heap.png"] = new(["boulder_a", "boulder_b"], 0.85f, Shadow: true),
        ["forest/rock_mossy.png"] = new(["boulder_a", "boulder_b"], 0.85f, Shadow: true),
        ["cave/pebble.png"] = new(["pebble", "rock"], 0.26f, Shadow: true),
        // Rooms' stones and oasis plants: tools/art/scenery/draw_room_nature.py.
        ["snow/rock_a.png"] = new(["rooms_snow_rock_a"], 0.95f, "scenery_rooms_snowstone", Shadow: true),
        ["snow/rock_b.png"] = new(["rooms_snow_rock_b"], 1.15f, "scenery_rooms_snowstone", Shadow: true),
        ["snow/rock_c.png"] = new(["rooms_snow_rock_c"], 1f, "scenery_rooms_snowstone", Shadow: true),
        ["snow/rock_low.png"] = new(["rooms_snow_rock_low"], 0.3f, "scenery_rooms_snowstone", Shadow: true),
        ["desert/rock_a.png"] = new(["rooms_desert_rock_a"], 0.95f, "scenery_rooms_desert", Shadow: true),
        ["desert/rock_b.png"] = new(["rooms_desert_rock_b"], 0.8f, "scenery_rooms_desert", Shadow: true),
        ["desert/stone_a.png"] = new(["rooms_desert_stone_a"], 0.34f, "scenery_rooms_desert", Shadow: true),
        ["desert/stone_b.png"] = new(["rooms_desert_stone_b"], 0.24f, "scenery_rooms_desert", Shadow: true),
        ["desert/grass_a.png"] = new(["rooms_desert_grass_a"], 0.5f, "scenery_rooms_desert", Shadow: true),
        ["desert/grass_b.png"] = new(["rooms_desert_grass_b"], 0.7f, "scenery_rooms_desert", Shadow: true),
        ["desert/grass_c.png"] = new(["rooms_desert_grass_c"], 0.65f, "scenery_rooms_desert", Shadow: true),
        ["desert/red_flower.png"] = new(["rooms_desert_red_flower"], 0.8f, "scenery_rooms_desert", Shadow: true),
        ["swamp/glow_shroom.png"] = new(["rooms_glow_shroom_a", "rooms_glow_shroom_b"], 0.5f, SceneryGlow.Material),
        ["rooms/web.png"] = new(["rooms_cave_web_a", "rooms_cave_web_b"], 1.05f, SceneryGlow.Material),
        ["rooms/web_tuft.png"] = new(["rooms_cave_web_tuft"], 0.32f, SceneryGlow.Material),
        ["rooms/web_strand.png"] = new(["rooms_cave_web_strand"], 1.3f, SceneryGlow.Material),
        ["swamp/rock.png"] = new(["rooms_swamp_rock"], 0.95f, "scenery_rooms_swampstone", Shadow: true),
        // Rooms: tools/art/scenery/draw_rooms.py.
        ["crypt/column.png"] = new(["rooms_column"], 2.2f, "scenery_rooms", Shadow: true, Turns: false),
        ["crypt/column_broken.png"] = new(["rooms_column_broken"], 1.9f, "scenery_rooms", Shadow: true),
        ["crypt/coffin.png"] = new(["rooms_coffin"], 1.55f, "scenery_rooms", Shadow: true, Turns: false),
        ["crypt/coffin_open.png"] = new(["rooms_coffin_open"], 0.95f, "scenery_rooms", Shadow: true, Turns: false),
        ["crypt/coffin_broken.png"] = new(["rooms_coffin_broken"], 0.9f, "scenery_rooms", Shadow: true, Turns: false),
        ["crypt/urns.png"] = new(["rooms_urns"], 0.8f, "scenery_rooms", Shadow: true),
        ["tomb/embalming_table.png"] = new(["rooms_embalming_table"], 1.1f, "scenery_rooms", Shadow: true, Turns: false),
        ["tomb/rubble.png"] = new(["rooms_sand_rubble"], 0.85f, "scenery_rooms", Shadow: true),
        ["sewer/skull.png"] = new(["rooms_skull"], 0.24f, "scenery_rooms", Shadow: true),
        ["sewer/skull_ribs.png"] = new(["rooms_skull_ribs"], 0.32f, "scenery_rooms", Shadow: true),
        ["sewer/skull_pile.png"] = new(["rooms_skull_pile"], 0.36f, "scenery_rooms", Shadow: true),
        ["sewer/block_small.png"] = new(["rooms_block"], 0.2f, "scenery_rooms", Shadow: true),
        ["sewer/block.png"] = new(["rooms_block"], 0.2f, "scenery_rooms", Shadow: true),
        ["sewer/rubble_pile.png"] = new(["rooms_rubble"], 0.5f, "scenery_rooms", Shadow: true),
        ["snow/crate.png"] = new(["rooms_snow_crate"], 1.25f, "scenery_rooms_snow", Shadow: true),
        ["snow/crate_low.png"] = new(["rooms_snow_crate_low"], 0.95f, "scenery_rooms_snow", Shadow: true),
        ["snow/barrel.png"] = new(["rooms_snow_barrel"], 0.95f, "scenery_rooms_snow", Shadow: true),
        ["snow/barrels.png"] = new(["rooms_snow_barrels"], 1.15f, "scenery_rooms_snow", Shadow: true),
        ["snow/woodpile.png"] = new(["rooms_snow_woodpile"], 0.85f, "scenery_rooms_snow", Shadow: true),
        ["snow/wagon.png"] = new(["rooms_snow_wagon"], 1.5f, "scenery_rooms_snow", Shadow: true),
        ["snow/drift_a.png"] = new(["rooms_drift_a"], 0.3f, "scenery_rooms_snow"),
        ["snow/drift_b.png"] = new(["rooms_drift_b"], 0.6f, "scenery_rooms_snow"),
        ["snow/drift_c.png"] = new(["rooms_drift_c"], 0.44f, "scenery_rooms_snow"),
        // Rooms: tools/art/scenery/draw_room_cuts.py.
        ["swamp/statue_knight.png"] = new(["rooms_swamp_statue_knight"], 2.6f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["cave/spire_a.png"] = new(["rooms_cave_spire_a"], 1.45f, "scenery_room_cuts", Shadow: true),
        ["cave/spire_b.png"] = new(["rooms_cave_spire_b"], 1.4f, "scenery_room_cuts", Shadow: true),
        ["cave/spire_c.png"] = new(["rooms_cave_spire_c"], 1.45f, "scenery_room_cuts", Shadow: true),
        ["swamp/spire.png"] = new(["rooms_swamp_spire"], 2f, "scenery_room_cuts", Shadow: true),
        ["cave/slab_a.png"] = new(["rooms_cave_slab_a"], 0.42f, "scenery_room_cuts", Shadow: true),
        ["cave/slab_b.png"] = new(["rooms_cave_slab_b"], 0.42f, "scenery_room_cuts", Shadow: true),
        ["cave/crystals.png"] = new(["rooms_cave_crystals"], 1.5f, "scenery_room_cuts", Shadow: true),
        ["cave/bridge_post.png"] = new(["rooms_cave_bridge_post"], 1.1f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["cave/fallen_beam.png"] = new(["rooms_cave_fallen_beam"], 0.95f, "scenery_room_cuts", Shadow: true),
        ["cave/mine_cart.png"] = new(["rooms_cave_mine_cart"], 1f, "scenery_room_cuts", Shadow: true),
        ["swamp/log.png"] = new(["rooms_swamp_log"], 0.95f, "scenery_room_cuts", Shadow: true),
        ["swamp/log_mossy.png"] = new(["rooms_swamp_log_mossy"], 0.95f, "scenery_room_cuts", Shadow: true),
        ["swamp/log_branched.png"] = new(["rooms_swamp_log_branched"], 1.2f, "scenery_room_cuts", Shadow: true),
        ["forest/log.png"] = new(["rooms_forest_log"], 0.65f, "scenery_room_cuts", Shadow: true),
        ["forest/log_fallen.png"] = new(["rooms_forest_log_fallen"], 1f, "scenery_room_cuts", Shadow: true),
        ["forest/sawn_log.png"] = new(["rooms_forest_sawn_log"], 0.7f, "scenery_room_cuts", Shadow: true),
        ["swamp/shrooms.png"] = new(["rooms_swamp_shrooms"], 0.42f, "scenery_room_cuts", Shadow: true),
        ["swamp/shrooms_grey.png"] = new(["rooms_swamp_shrooms_grey"], 0.5f, "scenery_room_cuts", Shadow: true),
        ["swamp/stump.png"] = new(["rooms_swamp_stump"], 2f, "scenery_room_cuts", Shadow: true),
        ["swamp/stump_low.png"] = new(["rooms_swamp_stump_low"], 1.15f, "scenery_room_cuts", Shadow: true),
        ["forest/stump.png"] = new(["rooms_forest_stump"], 1.05f, "scenery_room_cuts", Shadow: true),
        ["swamp/barrel.png"] = new(["rooms_swamp_barrel"], 0.9f, "scenery_room_cuts", Shadow: true),
        ["swamp/crate.png"] = new(["rooms_swamp_crate"], 1f, "scenery_room_cuts", Shadow: true),
        ["swamp/cauldron.png"] = new(["rooms_swamp_cauldron"], 1.1f, "scenery_room_cuts", Shadow: true),
        ["swamp/block_mossy.png"] = new(["rooms_swamp_block_mossy"], 0.95f, "scenery_room_cuts", Shadow: true),
        ["swamp/rubble.png"] = new(["rooms_swamp_rubble"], 1f, "scenery_room_cuts", Shadow: true),
        ["swamp/wall_stub.png"] = new(["rooms_swamp_wall_stub"], 1.5f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["swamp/skull_poles.png"] = new(["rooms_swamp_skull_poles"], 1.1f, "scenery_room_cuts", Shadow: true),
        ["swamp/skeleton_pole.png"] = new(["rooms_swamp_skeleton_pole"], 1.7f, "scenery_room_cuts", Shadow: true),
        ["crypt/bone_heap_a.png"] = new(["rooms_crypt_bone_heap_a"], 0.55f, "scenery_room_cuts", Shadow: true),
        ["crypt/bone_heap_b.png"] = new(["rooms_crypt_bone_heap_b"], 0.55f, "scenery_room_cuts", Shadow: true),
        ["crypt/bone_heap_c.png"] = new(["rooms_crypt_bone_heap_c"], 0.55f, "scenery_room_cuts", Shadow: true),
        ["crypt/bone_mound_a.png"] = new(["rooms_crypt_bone_mound_a"], 1.5f, "scenery_room_cuts", Shadow: true),
        ["crypt/bone_mound_b.png"] = new(["rooms_crypt_bone_mound_b"], 1.5f, "scenery_room_cuts", Shadow: true),
        ["crypt/bone_mound_c.png"] = new(["rooms_crypt_bone_mound_c"], 1.5f, "scenery_room_cuts", Shadow: true),
        ["crypt/bone_shelf.png"] = new(["rooms_crypt_bone_shelf"], 1.7f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["crypt/coffin_great.png"] = new(["rooms_crypt_coffin_great"], 1.05f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["rooms/barrel.png"] = new(["rooms_rooms_barrel"], 1f, "scenery_room_cuts", Shadow: true),
        ["rooms/barrel_broken.png"] = new(["rooms_rooms_barrel_broken"], 0.8f, "scenery_room_cuts", Shadow: true),
        ["rooms/barrel_stack.png"] = new(["rooms_rooms_barrel_stack"], 1.15f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["rooms/crate.png"] = new(["rooms_rooms_crate"], 1f, "scenery_room_cuts", Shadow: true),
        ["rooms/crate_turned.png"] = new(["rooms_rooms_crate_turned"], 1.15f, "scenery_room_cuts", Shadow: true),
        ["rooms/refuse_crate.png"] = new(["rooms_rooms_refuse_crate"], 0.95f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["rooms/sacks.png"] = new(["rooms_rooms_sacks"], 0.62f, "scenery_room_cuts", Shadow: true),
        ["rooms/sack_split.png"] = new(["rooms_rooms_sack_split"], 0.42f, "scenery_room_cuts", Shadow: true),
        ["sewer/stones.png"] = new(["rooms_sewer_stones"], 0.36f, "scenery_room_cuts", Shadow: true),
        ["desert/jar_red.png"] = new(["rooms_desert_jar_red"], 0.85f, "scenery_room_cuts", Shadow: true),
        ["desert/jar_green.png"] = new(["rooms_desert_jar_green"], 0.9f, "scenery_room_cuts", Shadow: true),
        ["desert/amphorae.png"] = new(["rooms_desert_amphorae"], 0.8f, "scenery_room_cuts", Shadow: true),
        ["desert/jars_low.png"] = new(["rooms_desert_jars_low"], 1.05f, "scenery_room_cuts", Shadow: true),
        ["tomb/jar_broken.png"] = new(["rooms_tomb_jar_broken"], 0.75f, "scenery_room_cuts", Shadow: true),
        ["desert/jars.png"] = new(["rooms_desert_jars"], 1.35f, "scenery_room_cuts", Shadow: true),
        ["tomb/gold_jar.png"] = new(["rooms_tomb_gold_jar"], 0.8f, "scenery_room_cuts", Shadow: true),
        ["tomb/gold_jars.png"] = new(["rooms_tomb_gold_jars"], 1.15f, "scenery_room_cuts", Shadow: true),
        ["desert/barrel.png"] = new(["rooms_desert_barrel"], 1.05f, "scenery_room_cuts", Shadow: true),
        ["desert/crate_cloth.png"] = new(["rooms_desert_crate_cloth"], 0.95f, "scenery_room_cuts", Shadow: true),
        ["desert/crate_melons.png"] = new(["rooms_desert_crate_melons"], 0.95f, "scenery_room_cuts", Shadow: true),
        ["desert/crate_oranges.png"] = new(["rooms_desert_crate_oranges"], 0.95f, "scenery_room_cuts", Shadow: true),
        ["desert/cart.png"] = new(["rooms_desert_cart"], 1.7f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["desert/hay_cart.png"] = new(["rooms_desert_hay_cart"], 1.8f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["forest/cart.png"] = new(["rooms_forest_cart"], 1.5f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["desert/well.png"] = new(["rooms_desert_well"], 2.05f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["desert/stall_a.png"] = new(["rooms_desert_stall_a"], 3f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["desert/stall_b.png"] = new(["rooms_desert_stall_b"], 3f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["desert/stall_c.png"] = new(["rooms_desert_stall_c"], 3f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["desert/stall_d.png"] = new(["rooms_desert_stall_d"], 3f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["desert/barrel_cactus.png"] = new(["rooms_desert_barrel_cactus"], 1.05f, "scenery_room_cuts", Shadow: true),
        ["desert/barrel_cactus_low.png"] = new(["rooms_desert_barrel_cactus_low"], 0.45f, "scenery_room_cuts", Shadow: true),
        ["desert/agave.png"] = new(["rooms_desert_agave"], 0.55f, "scenery_room_cuts", Shadow: true),
        ["desert/bones_a.png"] = new(["rooms_desert_bones_a"], 0.5f, "scenery_room_cuts", Shadow: true),
        ["desert/bones_b.png"] = new(["rooms_desert_bones_b"], 0.8f, "scenery_room_cuts", Shadow: true),
        ["tomb/column_sand.png"] = new(["rooms_tomb_column_sand"], 3.3f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["tomb/column_teal.png"] = new(["rooms_tomb_column_teal"], 3.3f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["desert/obelisk.png"] = new(["rooms_desert_obelisk"], 3.5f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["tomb/coffin_gold.png"] = new(["rooms_tomb_coffin_gold"], 2.2f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["tomb/basin_teal.png"] = new(["rooms_tomb_basin_teal"], 2.1f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["tomb/king_seated.png"] = new(["rooms_tomb_king_seated"], 3.6f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["trees/desert_crag.png"] = new(["rooms_trees_desert_crag"], 2.3f, "scenery_room_cuts", Shadow: true),
        ["forest/axe_stump.png"] = new(["rooms_forest_axe_stump"], 1.25f, "scenery_room_cuts", Shadow: true),
        ["forest/firewood.png"] = new(["rooms_forest_firewood"], 0.85f, "scenery_room_cuts", Shadow: true),
        ["forest/log_stack.png"] = new(["rooms_forest_log_stack"], 0.95f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["forest/log_rack.png"] = new(["rooms_forest_log_rack"], 1.2f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["forest/logs_upright.png"] = new(["rooms_forest_logs_upright"], 0.95f, "scenery_room_cuts", Shadow: true),
        ["forest/column.png"] = new(["rooms_forest_column"], 2.3f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["forest/column_broken.png"] = new(["rooms_forest_column_broken"], 1.55f, "scenery_room_cuts", Shadow: true),
        ["forest/headstone.png"] = new(["rooms_forest_headstone"], 1.05f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["forest/headstone_low.png"] = new(["rooms_forest_headstone_low"], 0.62f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["forest/grave_cross.png"] = new(["rooms_forest_grave_cross"], 1.25f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["forest/grave_cross_tied.png"] = new(["rooms_forest_grave_cross_tied"], 1.2f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["forest/mausoleum.png"] = new(["rooms_forest_mausoleum"], 5.2f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["swamp/house.png"] = new(["rooms_swamp_house"], 6.2f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["swamp/reed.png"] = new(["rooms_swamp_reed"], 0.55f, "scenery_room_cuts", Shadow: true),
        ["swamp/reeds_a.png"] = new(["rooms_swamp_reeds_a"], 0.85f, "scenery_room_cuts", Shadow: true),
        ["swamp/reeds_b.png"] = new(["rooms_swamp_reeds_b"], 0.8f, "scenery_room_cuts", Shadow: true),
        ["swamp/reed_bed.png"] = new(["rooms_swamp_reed_bed"], 0.95f, "scenery_room_cuts", Shadow: true),
        ["swamp/reed_wall.png"] = new(["rooms_swamp_reed_wall"], 1.4f, "scenery_room_cuts", Shadow: true),
        ["swamp/fern_a.png"] = new(["rooms_swamp_fern_a"], 0.42f, "scenery_room_cuts", Shadow: true),
        ["swamp/fern_b.png"] = new(["rooms_swamp_fern_b"], 0.38f, "scenery_room_cuts", Shadow: true),
        ["swamp/sprout.png"] = new(["rooms_swamp_sprout"], 0.18f, "scenery_room_cuts", Shadow: true),
        ["crypt/statue_left.png"] = new(["rooms_crypt_statue_left"], 2.1f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["crypt/statue_right.png"] = new(["rooms_crypt_statue_right"], 2.1f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["tomb/guard_right.png"] = new(["rooms_tomb_guard_right"], 3f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["tomb/gold_guard_right.png"] = new(["rooms_tomb_gold_guard_right"], 3.2f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["tomb/gold_guard_left.png"] = new(["rooms_tomb_gold_guard_left"], 3.2f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["tomb/guard_broken.png"] = new(["rooms_tomb_guard_broken"], 2.7f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["tomb/lion_guard.png"] = new(["rooms_tomb_lion_guard"], 2.9f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["tomb/lion_guard_dark.png"] = new(["rooms_tomb_lion_guard_dark"], 2.9f, "scenery_room_cuts", Shadow: true, Turns: false),
        ["tomb/throne_snake.png"] = new(["rooms_tomb_throne_snake"], 2.7f, "scenery_room_cuts", Shadow: true, Turns: false),
    };

    /// <summary>The story maps' own swaps, which go before <see cref="Models"/>. An authored room never uses them.</summary>
    private static readonly Dictionary<string, SceneryModel> StoryModels = new()
    {
        ["forest/column.png"] = new(["standing_stone"], 2.3f, Shadow: true),
        ["forest/column_broken.png"] = new(["standing_stone"], 2.3f, Shadow: true),
    };

    /// <summary>The model for <paramref name="sprite"/> (a path under assets/sprites/decor, or a full one), or null to draw the
    /// sprite. <paramref name="authoredRoom"/> is true on a board made from an authored room.</summary>
    public static SceneryModel? For(string sprite, bool authoredRoom)
    {
        if (!On) return null;
        string key = sprite.StartsWith(SpriteFolder) ? sprite[SpriteFolder.Length..] : sprite;
        return !authoredRoom && StoryModels.TryGetValue(key, out var own) ? own : Models.GetValueOrDefault(key);
    }
}
