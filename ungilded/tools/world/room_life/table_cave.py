"""Cave rooms."""
import random
from dress import dress, many, p
from marks import moss, scatter
from table_forest import hardwood, rare

GLOW, EMBER, DAY = (0.45, 0.95, 0.85), (1.0, 0.6, 0.28), (0.85, 0.9, 1.0)


def rows(cx, cz, count, wide, seed):
    """Threes of candle stubs in short bent rows."""
    rnd = random.Random(seed)
    return [(cx + (i % wide - (wide - 1) / 2) * .36 + rnd.uniform(-.04, .04), cz + (i // wide) * .32 + rnd.uniform(-.04, .04), rnd.randrange(360), 1.0 + i / count * .35) for i in range(count)]


DIM = (0.66, 0.76, 0.86)

dress("flooded_grotto",
      # Where the hermits sat, out on the island.
      p("r/boulder_a", 11.5, 7.55, 20, 1.1), p("w/blanket_folded", 10.5, 7.7, 20, 1.2), p("w/bowl_a", 10.0, 7.35, 0, 1.4), many("w/candle", [(10.9, 8.4, 0, 1.4), (11.6, 8.5, 60, 1.1)]),
      # One candle on the bank for each year.
      many("stubs", rows(6.2, 12.95, 6, 3, 3)), many("stubs", rows(6.25, 13.75, 4, 2, 8)), p("w/candle", 6.75, 13.75, 0, 1.4), p("r/rooms_block", 7.4, 13.3, 20, 1.5),
      # What people asked prayers with.
      p("r/rooms_block", 3.7, 2.45, 10, 1.6), p("w/chapel_gifts", 4.3, 2.6, 10, find="offerings"), p("w/bowl_a", 3.9, 2.9, 0, 1.4), p("w/bowl_b", 4.9, 2.8, 0, 1.4), p("w/herb_bundle_a", 3.4, 2.8, 90, 1.1, 0.03), p("wreath_flat", 5.3, 2.4, 0, 0.8, 0.02),
      p("w/carved_toy", 4.5, 3.05, 20, 1.2), many("w/candle", [(3.3, 2.4, 0, 1.4), (5.0, 2.35, 0, 1.2), (3.6, 3.1, 0, 1.5)]),
      p("urn_tall", 19.45, 11.4, 0, 1.1, find="jar"), p("urn_smashed", 19.4, 11.4, 0, 0.8, find="jar", after=True), p("r/pebble", 19.2, 11.8), p("r/rock", 19.7, 11.7),
      p("c/rooms_cave_crystals", 15.1, 1.5, 0, 0.95), many("r/rooms_glow_shroom_a", [(14.2, 2.3, 0, 1.1), (16.3, 1.6, 80), (1.4, 5.3, 20, 1.2), (6.6, 1.5, 0), (19.5, 5.5, 60, 1.1), (18.3, 10.4, 10, 0.9)]),
      many("r/rooms_glow_shroom_b", [(16.1, 2.2, 0, 1.1), (1.7, 5.0, 60), (6.2, 1.9, 40), (8.9, 8.3, 0, 0.9), (19.7, 5.9, 0, 0.8)]), p("bone_b", 14.6, 2.5, 30),
      moss("flooded_grotto", share=0.5), scatter("flooded_grotto", ["moss_patch_0", "moss_patch_1"], 9, y=0.012), many("s/foam", [(16.5, 11.5, 30, 0.8, 0.02), (6.5, 4.5, 100, 0.8, 0.02)], paint="sewer/film_afloat"), scatter("flooded_grotto", ["chips"], 5),
      rare(18.5, 4.5),
      lamps=[(15.2, 2.0, 1.0, GLOW, 2.0, 5.5), (10.6, 8.6, 1.4, (1.0, 0.85, 0.6), 1.5, 4.0), (1.8, 5.2, 0.6, GLOW, 1.0, 3.5), (6.4, 1.8, 0.6, GLOW, 1.0, 3.5), (4.2, 3.0, 1.2, EMBER, 1.6, 4.5), (6.2, 13.4, 1.3, EMBER, 0.8, 3.5)],
      finds=dict(look=(6.4, 13.4), offerings=(4.3, 2.7), jar=(19.4, 11.4), crack=(15.1, 1.8), rare=(18.5, 4.8)), own=[(11, 7)])

dress("cliff_hall",
      # The climbers' camp, between the high ledges.
      p("scorch", 9.6, 11.3, 0, 1.1, 0.012), p("ash", 9.6, 11.3, 40, 1.0, 0.014), many("r/rock", [(9.1, 11.1, 0, 0.7), (9.3, 11.75, 70, 0.7), (10.1, 11.55, 120, 0.7), (10.05, 10.95, 200, 0.7), (9.6, 10.8, 20, 0.6)]), p("w/kettle", 10.4, 11.9),
      p("w/straw_bed_b", 8.8, 13.1, 5), p("bedroll", 12.3, 12.9, -20), p("w/bowl_set", 10.9, 11.3, 30, 1.2), p("w/pan", 10.7, 12.4, 60),
      p("t/player_pack", 11.6, 12.2, 20, find="pack"), p("w/blanket_thrown", 11.6, 12.3, 60, 0.8, find="pack", after=True), p("w/rope_coil", 8.4, 12.2, 30, 1.2), p("r/rooms_block", 11.4, 10.8, 20, 1.5),
      # The way up, on the ledge that faces the camera.
      p("climb_rope", 12.4, 6.06, mz=14.06, mt=0, size=(1, 1.0, 1)), p("t/player_pack", 12.7, 5.1, 200, mz=13.1, mt=200, find="ledge"), p("bone_b", 11.6, 4.6, 50), p("bone_a", 17.0, 11.2, 80), p("bone_a", 5.6, 11.4, 10), p("r/rooms_skull_ribs", 6.3, 10.9, 30),
      many("ash", [(16.4, 11.8, 0, 1.3, 0.012), (17.6, 10.6, 90, 1.1, 0.012), (5.2, 10.8, 40, 1.2, 0.012), (11.4, 3.2, 10, 1.4, 0.012)]),
      # The one who fell.
      p("cairn", 6.05, 2.5, 0, 0.92), p("w/candle_stub", 5.1, 3.25, 0, 1.5), p("w/boots", 7.3, 3.2, 20), p("wreath_flat", 6.2, 3.3, 0, 0.7, 0.02),
      p("c/rooms_cave_slab_a", 19.5, 4.5, 80, find="crack"), p("c/rooms_cave_slab_a", 19.6, 3.6, 150, find="crack", after=True), p("s/rat_hole", 20.0, 4.5, 270, 1.0, find="crack", after=True),
      many("r/rooms_glow_shroom_a", [(1.4, 11.4), (17.4, 2.5, 40)]), p("r/rooms_glow_shroom_b", 1.8, 11.8, 30), scatter("cliff_hall", ["chips", "r/pebble"], 14), scatter("cliff_hall", ["moss_patch_0", "moss_patch_1"], 6, y=0.012),
      hardwood(15.5, 2.6), rare(18.5, 12.6),
      lamps=[(6.0, 3.4, 1.1, EMBER, 1.0, 3.5), (12.4, 7.4, 2.0, DAY, 1.4, 5.0, dict(mz=15.0)), (10.2, 12.2, 1.4, EMBER, 1.0, 4.5)],
      finds=dict(look=(6.0, 2.6), pack=(11.6, 12.2), ledge=(12.4, 6.5, dict(mz=14.4)), crack=(19.5, 4.5), hardwood=(15.5, 3.0), rare=(18.5, 12.9)))

dress("dig_site",
      p("dug", 14.9, 10.5, 0, 1.65, 0.014, mt=0), p("dug", 4.4, 12.3, 0, 1.05, 0.014, mt=0), p("dug", 5.2, 2.4, 0, 1.15, 0.014, mt=0),
      # The scholar's grid.
      many("stakes", [(13.7, 11.75), (16.0, 11.75), (13.7, 9.25), (16.0, 9.25), (12.6, 10.5, 90), (17.2, 10.5, 90), (3.4, 13.1), (5.5, 13.1), (3.9, 3.4), (6.1, 3.4), (7.0, 2.4, 90)]),
      p("w/plank_walk", 14.9, 10.5, 0, (0.8, 1, 1.15), 0.03), p("w/loft_boards", 11.6, 8.6, 12), p("s/shovel", 16.6, 11.2, 20), p("w/rope_coil", 12.3, 11.9, 0, 1.1), p("lantern_out", 13.4, 11.95, 0, 1.3),
      # Where the earth went.
      p("s/old_barrow", 12.95, 14.4, 8), many("spoil", [(9.2, 3.7, 20, 0.85), (6.6, 6.0, 80, 0.72)]), p("s/shovel", 10.0, 4.3, 200), p("s/sieve", 8.2, 3.2, 20, 1.2), p("w/bucket", 7.6, 4.4), scatter("dig_site", ["chips", "r/pebble"], 14, ":"),
      # The scholar's table.
      p("w/notes_table", 12.4, 1.45), p("w/loft_stool", 12.5, 2.2, 10), many("w/bowl_a", [(12.1, 1.35, 0, 1.2, 0.53)]), p("w/pot_a", 12.75, 1.35, 0, 0.9, 0.53), p("bone_a", 12.4, 1.65, 20, 0.8, 0.53), p("w/basket_b", 13.3, 2.3), p("w/paper_rolls", 11.6, 2.2, 40),
      p("c/rooms_rooms_crate", 10.5, 1.5, 6, 0.95, find="crate"), p("w/crate_a", 10.5, 1.5, 6, 1.1, find="crate", after=True), p("w/plank_walk", 9.6, 2.3, 60, (0.4, 1, 0.4), find="crate", after=True),
      p("r/outer_grave_slab", 6.7, 12.4, 75), p("s/scrap_rag", 6.2, 11.6),
      rare(17.5, 3.5),
      lamps=[(13.6, 12.0, 1.2, DIM, 1.8, 5.5), (12.4, 2.3, 1.5, DIM, 1.5, 5.0), (5.4, 12.6, 1.4, DAY, 0.8, 4.0)],
      finds=dict(look=(14.9, 11.0), sieve=(8.0, 3.6), crate=(10.5, 1.5), stone=(6.7, 12.4), rare=(17.5, 3.8)))

dress("webbed_cavern",
      # The larder.
      p("cocoon", 8.4, 3.2, 20, 0.85), p("w/boots", 9.2, 2.95, 110, 1.0, 0.06), many("cocoon_small", [(7.0, 2.4, 60), (9.3, 4.3, 100, 1.1), (6.4, 3.6, 10, 0.9), (8.2, 1.7, 40)]), many("cocoon_small", [(14.6, 12.4, 30), (15.6, 11.6, 100, 1.1), (6.8, 8.4, 70), (17.3, 6.5, 20)]),
      p("t/player_pack", 7.4, 3.5, 200, 1.1, find="pack"), p("r/rooms_cave_web_a", 7.4, 3.5, 20, 0.9, 0.16, find="pack"), p("w/pan", 7.9, 4.6, 40, 1.1), p("w/bottles_b", 6.6, 4.5, 0, 1.0), p("w/cart_wheel", 10.6, 2.2, 30, 0.9, 0.03, tip=88),
      # Bat leavings under their roost.
      p("ash", 17.0, 10.6, 0, 1.6, 0.012), p("ash", 16.3, 11.4, 80, 1.3, 0.013), many("bone_a", [(16.8, 10.7, 20, 0.6), (17.3, 10.9, 80, 0.55), (16.9, 11.1, 140, 0.6)]), many("bone_b", [(17.2, 10.4, 0, 0.6), (16.5, 10.9, 60, 0.55)]),
      p("c/rooms_cave_slab_a", 2.45, 11.5, 80, mt=100, find="ledge"), p("c/rooms_cave_slab_a", 2.7, 12.3, 150, find="ledge", after=True), p("s/rat_hole", 1.02, 11.5, 90, 1.2, find="ledge", after=True),
      many("s/web_corner", [(5.02, 0.03, 0, 1.4, 1.0), (13.02, 0.03, 0, 1.3, 1.1)], back=True, paint="sewer/film"), many("s/web_strand", [(6.2, 0.05, 0, 1.4, 0.9), (15.2, 0.05, 0, 1.3, 1.0)], back=True, paint="sewer/film"),
      scatter("webbed_cavern", ["chips", "r/pebble"], 14), many("r/rooms_glow_shroom_a", [(1.5, 5.4), (18.6, 4.4, 30)]), p("r/rooms_glow_shroom_b", 1.8, 5.2, 40),
      hardwood(12.5, 7.5), rare(8.5, 13.3),
      lamps=[(8.2, 3.8, 1.5, DAY, 1.4, 5.0), (1.8, 5.4, 0.6, GLOW, 0.9, 3.5), (17.0, 10.4, 1.6, DAY, 0.8, 4.0)],
      finds=dict(look=(8.8, 3.2), pack=(7.2, 3.8), bones=(16.9, 10.8), ledge=(2.4, 11.5), hardwood=(12.5, 7.9), rare=(8.5, 13.600000000000001)))

dress("mine",
      # The line from the vein to the way out.
      many("rails", [(x, 3.5) for x in (6.0, 8.0, 10.0, 12.0, 14.0, 16.0)]), p("rails", 18.1, 3.65, 8), p("c/rooms_cave_mine_cart", 5.5, 2.5, 20), p("chips", 4.6, 3.4, 0, 1.2), many("r/rock", [(4.4, 2.9, 0, 0.9), (6.5, 3.0, 40, 0.8), (17.4, 4.2, 100, 0.9)]),
      many("rails", [(x, 8.5) for x in (4.0, 6.0, 8.0)]), p("c/rooms_cave_mine_cart", 10.5, 8.5, 0, find="cart"), p("c/rooms_cave_mine_cart", 10.5, 8.5, 0, find="cart", after=True), many("r/rock", [(9.7, 9.2, 20, 0.9), (11.4, 8.1, 60, 1.0), (11.2, 9.1, 150, 0.8)]), p("s/shovel", 11.6, 8.9, 40),
      # Props nobody mended.
      p("w/prop_beam", 9.5, 0.1, back=True, size=(0.75, 0.72, 0.8)), p("c/rooms_cave_fallen_beam", 14.5, 10.5, 30), p("w/loft_boards", 13.4, 9.6, 50, 0.9), p("chips", 13.7, 10.3, 0, 1.3),
      # The crew room.
      p("w/notes_table", 23.5, 11.5), p("w/strongbox", 23.5, 11.45, 0, 0.8, 0.53, find="paybox"), p("w/strongbox_open", 23.5, 11.45, 0, 0.8, 0.53, find="paybox", after=True), p("w/loft_stool", 23.6, 12.4, 0, 1.1), p("w/coal_bin", 21.5, 12.45), many("lantern_out", [(20.4, 11.6, 0, 1.2), (20.65, 12.0, 60, 1.2), (22.7, 11.3, 0, 1.2)]),
      p("w/boots", 20.4, 9.2, 80, 1.1), p("w/bucket", 19.6, 9.9), p("w/bowl_set", 21.3, 11.5, 30, 1.2),
      p("w/crate_c", 22.5, 4.5, 80), p("s/shovel", 22.2, 5.3, 160), p("w/rope_coil", 22.5, 4.5, 0, 1.2, 0.36),
      # The one vein they left.
      p("c/rooms_cave_crystals", 18.5, 2.4, 0, 0.9, find="vein"), p("c/rooms_cave_crystals", 18.5, 2.4, 0, 0.55, find="vein", after=True), p("chips", 18.0, 3.0, 0, 1.2, find="vein", after=True),
      p("r/boulder_b", 3.4, 11.4, 30, 0.9, find="ore", trip=True, solid=False), p("w/iron_scrap", 3.4, 11.7, 20, 0.5, find="ore", trip=True, solid=False), p("chips", 3.4, 11.4, find="ore", after=True),
      p("r/boulder_a", 21.4, 7.5, 80, 0.9, find="ore_2", trip=True, solid=False), p("chips", 21.4, 7.5, find="ore_2", after=True),
      scatter("mine", ["chips", "r/pebble"], 16),
      lamps=[(23.2, 12.0, 1.4, DIM, 2.4, 5.5), (5.6, 3.2, 1.6, DIM, 1.0, 4.0), (18.5, 2.9, 0.9, (0.45, 0.75, 1.0), 1.6, 4.0), (10.6, 8.8, 1.5, DIM, 1.2, 4.0)],
      finds=dict(look=(5.5, 2.7), paybox=(23.5, 11.6), cart=(10.5, 8.6), vein=(18.5, 2.7), ore=(3.4, 11.4), ore_2=(21.4, 7.5)), own=[(5, 2), (10, 8), (14, 10), (21, 12), (23, 11), (22, 4), (18, 2)])

RING = [(-.5, -.2, 0), (-.32, .42, 70), (.45, .28, 120), (.42, -.33, 200), (0, -.52, 20), (.08, .55, 160)]
dress("cave_mouth",
      # The fire, the bed and the wood, near the dry end.
      p("scorch", 9.4, 6.4, 0, 1.15, 0.012), p("ash", 9.4, 6.4, 40, 1.1, 0.014), many("r/rock", [(9.4 + a, 6.4 + b, t, 0.75) for a, b, t in RING]), p("w/kettle", 10.3, 6.9), many("s/scrap_bark", [(9.3, 6.4, 20, 1.6, 0.03), (9.5, 6.45, 100, 1.5, 0.03)]), p("r/rooms_block", 8.2, 5.7, 30, 1.6), p("r/rooms_block", 9.0, 7.6, 80, 1.6),
      p("r/life_log_pile", 12.45, 3.5, 90, 0.56), p("c/rooms_forest_firewood", 11.5, 2.6, 20, 0.85, solid=False), many("s/scrap_bark", [(11.7, 4.3, 0, 1.6), (12.6, 4.5, 70, 1.5)]), p("w/basket_b", 11.6, 4.6, 0, 1.2),
      p("w/straw_bed_b", 10.6, 9.3, 8, 1.1, find="bed"), p("w/straw_bed_b", 10.6, 9.3, 8, (1.1, 0.5, 1.2), find="bed", after=True), p("r/life_leaf_drift", 10.5, 9.0, 10, 0.8), p("w/blanket_folded", 11.2, 9.1, 60, 1.1),
      # One hard winter.
      p("c/rooms_desert_bones_b", 5.9, 1.7, 20, 1.0), p("c/rooms_desert_bones_a", 8.4, 2.4, 100, 0.9),
      p("cairn", 5.5, 3.5, 0, 0.72, find="cairn"), p("cairn", 5.5, 3.5, 0, (0.72, 0.4, 0.8), find="cairn", after=True),
      # What the wind brings in.
      many("r/life_leaf_drift", [(3.2, 1.5, 0, 0.9), (2.6, 10.9, 180, 1.0), (5.6, 11.4, 170, 0.9), (4.2, 8.2, 60, 0.7)]), many("r/grass_low_a", [(1.4, 1.5, 0), (2.1, 2.2, 60, 0.9), (1.5, 10.6, 20), (2.4, 11.5, 90, 0.9), (1.2, 4.3, 10, 0.8)]), many("r/grass_low_b", [(2.9, 1.3, 30), (1.3, 9.6, 0, 0.9), (3.5, 11.5, 40, 0.9)]),
      scatter("cave_mouth", ["chips", "r/pebble"], 10),
      lamps=[(12.0, 4.0, 1.5, EMBER, 0.8, 4.0)],
      finds=dict(look=(12.4, 3.7), bed=(10.6, 9.2), cairn=(5.5, 3.5)), own=[(5, 3), (12, 3)])

dress("rope_bridge",
      # The toll keeper's post.
      p("w/notes_table", 9.5, 11.5, 0, 1.0), p("w/strongbox", 9.6, 11.45, 0, 0.75, 0.53, find="toll"), p("w/strongbox_open", 9.6, 11.45, 0, 0.75, 0.53, find="toll", after=True), p("w/loft_stool", 9.5, 12.35, 0, 1.1), p("lantern_out", 8.6, 11.5, 0, 1.3), p("w/mug_a", 9.2, 11.6, 0, 1.5, 0.53), p("bedroll", 7.0, 12.4, 10),
      p("scorch", 7.6, 10.6, 0, 0.8, 0.012), p("ash", 7.6, 10.6, 30, 0.8, 0.014), many("r/rock", [(7.6 + a * .8, 10.6 + b * .8, t, 0.6) for a, b, t in RING]), p("w/kettle", 8.3, 10.3),
      # For the next mending.
      p("w/crate_c", 6.5, 5.5, 90), p("w/rope_coil", 6.5, 5.4, 20, 1.5, 0.36, find="rope"), p("w/rope_coil", 6.9, 6.3, 80, 1.5, find="rope", after=True), many("w/loft_boards", [(7.9, 4.6, 10), (8.0, 4.9, 4, 1.0, 0.02), (7.95, 4.7, 16, 0.9, 0.17)]), p("w/rope_coil", 7.4, 5.7, 120, 1.3), p("w/tool_roll", 5.7, 6.3, 20, 1.3),
      many("w/rope_coil", [(11.5, 6.68, 0, 1.0, 0.55), (11.5, 9.72, 0, 1.0, 0.55), (16.5, 6.7, 10, 1.0, 0.5)]), p("lantern_out", 11.1, 7.1, 0, 1.3),
      p("s/worn_path", 1.0, 7.6, 0, (1.0, 1, 1.5), 0.008, paint="sewer/film"), scatter("rope_bridge", ["chips", "r/pebble"], 16), many("r/rooms_glow_shroom_a", [(20.6, 10.4), (19.4, 3.5, 40)]),
      rare(4.5, 11.5),
      lamps=[(8.7, 11.6, 1.2, DIM, 2.4, 5.5), (11.2, 7.2, 1.2, DIM, 1.6, 4.5), (6.8, 5.4, 1.4, DIM, 0.8, 3.5), (20.4, 10.2, 0.6, GLOW, 0.8, 3.0)],
      finds=dict(look=(11.5, 6.8), toll=(9.5, 11.6), rope=(6.6, 5.6), rare=(4.5, 11.8)), own=[(9, 11), (6, 5)])

dress("squeeze",
      # Too wide to take through.
      p("t/player_pack", 4.4, 5.3, 30, 1.1, find="pack"), p("w/blanket_thrown", 4.3, 5.3, 60, 0.9, find="pack", after=True), p("w/rubbish_sack_a", 8.4, 3.3, 20, 0.7), p("w/basket_a", 7.4, 2.5, 0, 1.2), p("w/boots", 7.7, 4.4, 50, 1.0), p("w/pan", 5.4, 3.4, 70, 1.1), p("w/cart_wheel", 9.5, 2.35, 10, 1.0, 0.03, tip=88),
      many("tideline", [(7.02, 5.5, 90, (0.5, 1.2, 1), 0.72), (7.02, 5.4, 90, (0.45, 1, 1), 0.58), (10.02, 5.5, 90, (0.5, 1.2, 1), 0.7)]), p("s/scrap_rag", 7.3, 5.8, 20, 1.3),
      p("t/player_pack", 13.25, 6.55, 100, 0.85, find="gap"), p("s/scrap_rag", 13.4, 7.2, 60, 1.4), p("s/scrap_rag", 13.4, 6.6, 20, 1.4, find="gap", after=True), p("chips", 13.6, 8.3),
      # Where the thieves waited.
      p("scorch", 21.0, 4.3, 0, 0.9, 0.012), p("ash", 21.0, 4.3, 0, 0.9, 0.014), many("r/rock", [(21.0 + a * .8, 4.3 + b * .8, t, 0.6) for a, b, t in RING]), p("w/bottles_a", 22.6, 3.4, 0, 1.2), p("bedroll", 23.2, 7.6, 10), p("w/crate_c", 25.5, 7.5, 10), p("w/game_board", 25.5, 7.5, 0, 1.0, 0.36), p("w/loft_stool", 24.7, 8.2, 0, 1.1),
      many("bone_a", [(23.6, 2.5, 20), (24.1, 2.9, 100, 0.9)]), p("bone_b", 23.3, 2.9, 60), p("r/rooms_skull", 23.7, 2.9, 200), p("r/rooms_skull_ribs", 24.2, 2.4, 120),
      scatter("squeeze", ["chips", "r/pebble"], 14), many("r/rooms_glow_shroom_a", [(14.5, 9.5), (3.4, 5.6, 40)]),
      rare(18.5, 4.5),
      lamps=[(21.2, 4.2, 1.3, EMBER, 2.2, 6.0), (14.4, 9.2, 0.7, GLOW, 1.0, 3.5), (4.6, 4.4, 1.6, DAY, 1.6, 5.5), (10.4, 5.0, 1.4, DAY, 0.9, 4.0)],
      finds=dict(look=(7.4, 5.5), pack=(4.4, 5.2), gap=(13.4, 6.7), rare=(18.5, 4.8)), own=[(25, 7)])

dress("root_hollow",
      # Great roots come down the walls and spread over the floor.
      many("clawed_trunk", [(2.25, 2.25, 40, (1.35, 0.82, 1.35)), (8.25, 2.25, 200, (1.2, 0.8, 1.2)), (2.25, 9.4, 260, (1.1, 0.8, 1.1))], solid=False),
      p("r/life_den_roots", 9.25, 2.12, 0, (0.56, 0.86, 0.5), solid=False), p("r/life_den_roots", 9.4, 2.1, 0, (0.42, 0.8, 0.4), solid=False), p("r/life_den_roots", 1.12, 3.9, 90, (0.7, 0.86, 0.5), solid=False), p("r/life_den_roots", 1.1, 4.3, 90, (0.45, 0.8, 0.4), solid=False),
      many("s/vault_roots", [(2.7, 2.05, 0, (1.1, 1.0, 1)), (8.6, 2.05, 0, (1.2, 1.0, 1))]), many("c/rooms_cave_slab_a", [(3.4, 1.9, 60, 1.5), (1.3, 8.5, 90, 1.7)], solid=False),
      # What they broke out of the roof.
      p("r/life_rockfall", 5.0, 5.0, 30, 0.85, solid=False), many("r/boulder_a", [(1.6, 4.4, 70, 0.6), (9.9, 3.4, 130, 0.7)], solid=False),
      many("r/rooms_glow_shroom_a", [(3.4, 4.2, 0, 1.3), (6.4, 5.6, 60, 1.2), (8.6, 3.4, 100, 1.3), (2.4, 8.4, 20, 1.2), (8.4, 8.6, 140, 1.1)]), many("r/rooms_glow_shroom_b", [(3.8, 4.0, 40, 1.2), (6.3, 4.4, 0, 1.2), (8.9, 3.8, 60, 1.2), (2.9, 8.7, 90, 1.1), (6.6, 9.4, 0, 1.0)]),
      many("r/life_fern_a", [(3.4, 5.9), (7.2, 3.0, 60)]), p("r/life_leaf_drift", 6.4, 7.0, 20, 0.9), scatter("root_hollow", ["moss_patch_0", "moss_patch_1"], 10, y=0.012), scatter("root_hollow", ["chips", "r/pebble"], 10),
      lamps=[(4.8, 4.2, 1.0, GLOW, 2.0, 5.0), (8.6, 3.8, 0.8, GLOW, 1.4, 4.0), (2.8, 8.4, 0.8, GLOW, 1.0, 3.5)],
      finds=dict(look=(5.0, 6.4), roots=(4.0, 3.4), shrooms=(8.4, 3.8)), own=[(4, 4), (5, 4), (4, 5), (5, 5)])
