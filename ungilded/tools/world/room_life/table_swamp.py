"""Swamp rooms."""
from dress import dress, many, p
from marks import moss, scatter

dress("causeway",
      # Army work, and what is left of it.
      many("kerb_a", [(3.5, 9.88), (6.5, 9.88), (8.5, 9.88, 6), (19.6, 9.88), (22.5, 9.88)]), many("kerb_b", [(4.5, 9.88), (7.5, 7.12, 180), (20.6, 7.12, 180), (3.5, 7.12, 180)]), many("kerb_c", [(5.5, 7.12, 180), (9.4, 9.88), (21.6, 9.88), (19.5, 7.12, 180)]),
      p("r/outer_road_marker", 2.5, 6.5, 10), many("w/plank_walk", [(10.5, 9.45, 90, (0.9, 1, 0.75), 0.03), (6.5, 7.45, 90, (0.9, 1, 0.75), 0.03)]), p("w/loft_boards", 8.2, 8.9, 14),
      # The cart that left the road.
      p("w/cart_wheel", 8.35, 6.45, 25, 1.2, -0.22), p("w/crate_b", 7.7, 6.25, 30, 1.1, -0.12, find="wheel"), p("r/life_driftwood", 6.6, 5.4, 20, 0.7, -0.12, solid=False), p("w/sack_b", 7.0, 6.6, 60, 0.9, -0.2),
      p("w/candle_stub", 11.0, 5.2, 0, 1.6), p("wreath_flat", 11.9, 5.1, 0, 0.7, 0.02), p("w/chapel_gifts", 18.8, 8.5, 0, 0.8, find="base", after=True),
      many("r/life_rush_a", [(13.4, 4.3), (13.2, 4.8, 90), (2.7, 11.4, 50), (24.6, 10.7, 30), (24.3, 4.7, 90), (19.6, 5.8, 10)]), many("r/life_rush_b", [(13.7, 4.5, 40), (3.3, 5.5), (12.4, 11.7, 70)]), many("r/life_reed_a", [(5.0, 6.3, 20), (24.7, 5.6), (3.4, 12.4, 90)]), many("r/life_reed_b", [(8.6, 3.4), (17.4, 11.2, 40)]),
      p("s/scrap_rag", 13.6, 5.0), many("r/life_lily_b", [(6.5, 11.3, 0, 1, 0.012), (20.5, 11.6, 70, 1, 0.012), (20.0, 3.1, 140, 1, 0.012)]), p("r/life_lily_a", 14.6, 3.0, 0, 1, 0.012),
      moss("causeway", "_", "~w", 0.5), scatter("causeway", ["moss_patch_0", "moss_patch_1"], 9, "_", y=0.013), scatter("causeway", ["crack_0", "crack_1"], 5, "_", 2, y=0.011), scatter("causeway", ["chips"], 5, "_", 3),
      lamps=[], finds=dict(look=(11.5, 4.5), wheel=(8.4, 6.5), base=(18.5, 9.5), rushes=(13.4, 4.5)), own=[])

dress("reed_maze",
      # The crop, tied and set up to dry.
      many("stook", [(13.5, 4.5, 0, 1.05), (2.5, 3.5, 45, 1.0), (3.5, 2.5, 90, 0.95), (15.5, 2.5, 0, 1.0), (16.5, 2.45, 60, 0.95)]), p("w/rope_coil", 14.3, 3.7, 0, 0.9), p("w/laundry_bundle_b", 12.7, 3.6, 30), many("s/drift_branch", [(12.4, 4.5, 20), (3.6, 3.4, 80, 0.8)]),
      # The cutters' signs.
      many("reed_knot", [(14.5, 8.5), (8.45, 11.4, 90), (4.5, 12.5, 20), (15.5, 5.5, -20), (6.5, 14.5)]),
      p("r/life_bough_shelter", 1.0, 5.45, 90, 0.95), p("w/straw_bed_b", 1.1, 5.5, 95, 0.8), p("bedroll", 1.4, 5.3, 80, 0.9, 0.12, find="shelter"), p("lantern_out", 2.0, 6.1, 0, 1.3), p("w/jar_a", 2.1, 4.8, 0, 1.2), p("scorch", 2.6, 5.0, 0, 0.7, 0.012),
      many("decoy", [(8.4, 8.7, 20, 1.1, 0.01), (9.4, 7.8, 200, 1.1, 0.01), (9.8, 8.9, 100, 1.0, 0.01)]), p("r/life_lily_b", 8.8, 7.3, 0, 0.9, 0.012),
      many("r/life_reed_a", [(7.3, 9.6), (10.8, 9.5, 60), (6.7, 6.4, 120)]), many("r/life_reed_b", [(10.6, 6.3, 30), (7.4, 6.3)]),
      lamps=[(2.0, 5.6, 1.4, (0.75, 0.9, 1.0), 0.8, 4.0)],
      finds=dict(look=(14.5, 8.5), shelter=(1.7, 5.5), knots=(8.5, 11.4), stook=(13.5, 4.5)), own=[(13, 4), (2, 3)])

RUSH = ["r/life_rush_a", "r/life_rush_b"]
MIST, WITCH = (0.75, 1.0, 0.85), (0.55, 1.0, 0.6)


def lilies(*places):
    """Leaves on the water: (kind, x, z, turn)."""
    return [p("r/life_lily_" + k, x, z, t, 1, 0.012) for k, x, z, t in places]


dress("sunken_ruin",
      # One floor on another, broken open at the side.
      many("r/outer_step_stone", [(8.5, 15.5, 0, (1.35, 0.6, 1.3)), (8.45, 15.45, 90, (1.2, 0.6, 1.15), 0.3), (8.55, 15.45, 0, (0.95, 0.6, 0.95), 0.6)]), many("r/life_slabs_loose", [(9.8, 16.3, 20, 0.8), (6.8, 15.6, 100, 0.8)]), p("moss_patch_0", 9.6, 15.2, 0, 1.0, 0.013),
      # The first floor, under water now.
      p("r/rooms_column_broken", 9.5, 12.5, 0, 0.95, -0.3), p("r/rooms_column", 13.5, 12.5, 0, 1.0, -0.45), p("r/outer_column_broken", 11.8, 6.5, 0, 0.95, -0.25),
      p("r/life_trough", 7.4, 8.6, 80, 0.62, -0.12, find="font"), p("r/life_trough", 7.4, 8.6, 80, 0.62, 0.0, find="font", after=True, tip=24), p("w/bowl_b", 5.6, 8.9, 0, 1.5), p("w/candle_stub", 5.4, 8.2, 0, 1.6),
      p("r/life_farm_low_1", 8.5, 2.45, 0, 0.98), p("r/life_ivy_b", 8.5, 3.02, 0, 0.8), p("s/gilt_corner", 8.7, 3.4, 20, 1.2, find="wall", after=True),
      lilies(("a", 10.6, 11.4, 20), ("b", 8.4, 10.6, 80), ("b", 12.2, 10.6, 200), ("c", 9.4, 5.7, 0), ("b", 13.4, 5.4, 60), ("b", 14.6, 11.6, 120)), p("r/life_foam_ring", 11.4, 12.3, 0, 0.8, 0.012), p("r/life_foam_ring", 8.0, 6.3, 60, 0.7, 0.012),
      many("r/life_rush_a", [(6.4, 8.0), (14.4, 13.2, 60), (9.3, 4.6, 120)]), many("r/life_rush_b", [(14.7, 12.9), (15.4, 6.4, 40)]), many("r/life_iris_a", [(7.5, 11.5), (13.6, 4.5, 60)]), p("r/life_reed_a", 16.3, 9.4), p("r/life_reed_b", 9.4, 13.4),
      moss("sunken_ruin", "_", "~", 0.5), scatter("sunken_ruin", ["moss_patch_0", "moss_patch_1"], 9, "_", y=0.013), scatter("sunken_ruin", ["crack_0", "crack_1"], 7, "_", 2, y=0.011), scatter("sunken_ruin", ["chips"], 5, "_", 3), scatter("sunken_ruin", ["r/mushroom", "r/life_fern_b"], 10, ".", 4),
      lamps=[(8.6, 14.4, 2.2, MIST, 1.0, 5.0), (7.2, 8.6, 1.6, MIST, 1.0, 4.0)], finds=dict(look=(9.0, 14.8), wall=(8.5, 3.4), font=(6.6, 8.6)), own=[(8, 2)])

dress("stilt_house",
      # Her alarm.
      p("bell_cord", 4.6, 8.12, 0, 1.0), many("w/loft_boards", [(3.8, 9.4, 90, 0.8, 0.02)]),
      # The trade: what is bottled, what hangs to dry, what boils.
      p("w/crate_c", 12.5, 4.5, 0, 1.0), many("w/bottles_a", [(12.25, 4.4, 0, 1.2, 0.36)]), p("w/bottles_b", 12.75, 4.5, 40, 1.3, 0.36, find="jars"), p("w/jar_a", 12.55, 4.65, 0, 1.4, 0.36), p("w/bottles_a", 13.4, 5.5, 70, 1.1, solid=False),
      p("long_pole", 14.7, 6.14, 0, (0.7, 1.5, 1), solid=False), many("w/herb_bundle_a", [(14.1, 6.16, 0, 1.4, 1.4), (15.3, 6.16, 40, 1.4, 1.4)]), p("w/herb_bundle_b", 14.7, 6.16, 0, 1.4, 1.4, find="herbs"), p("w/basket_a", 13.3, 6.6, 0, 1.2),
      p("w/crate_a", 7.5, 5.5, 12, 1.2, find="crate"), p("w/crate_a", 7.2, 5.4, 60, 1.2, find="crate", after=True), p("w/bucket", 8.3, 5.4, 30, 0.9, solid=False),
      many("r/mushroom", [(10.6, 10.6, 0, 1.6), (6.4, 10.4, 60, 1.5)]), p("w/bowl_set", 11.4, 5.5, 0, 1.3), p("w/broom", 10.9, 5.3, 80, 1.0, solid=False), many("w/candle_stub", [(5.4, 8.2, 0, 1.6), (6.6, 6.3, 0, 1.5)]), p("w/rope_coil", 9.5, 13.4, 0, 1.1), p("r/life_eel_trap", 10.4, 12.6, 70, 0.9), p("w/bucket", 9.4, 11.7, 0, 0.9),
      lilies(("a", 5.6, 12.4, 0), ("b", 13.4, 13.0, 90), ("c", 4.9, 3.0, 40), ("b", 15.4, 10.4, 0), ("b", 5.4, 10.8, 200)), many("r/life_reed_a", [(3.4, 12.4), (15.6, 3.4, 60)]), many("r/life_reed_b", [(3.6, 5.4, 60), (16.4, 12.6)]), many("r/life_rush_a", [(3.5, 10.6), (16.5, 9.6, 60)]),
      lamps=[(12.4, 5.2, 1.2, (1.0, 0.75, 0.4), 1.4, 4.0), (7.6, 6.0, 1.2, WITCH, 1.1, 4.0), (4.8, 8.8, 1.4, MIST, 0.6, 3.5)], finds=dict(look=(4.6, 8.6), jars=(12.6, 5.3), herbs=(14.7, 6.5), crate=(7.5, 6.3)), own=[(12, 4), (7, 5)])

dress("drowned_grove",
      # The dam, still kept in repair.
      p("beaver_dam", 18.5, 12.0, 0, 1.0, -0.12), many("s/branch", [(15.4, 10.6, 20), (20.4, 10.6, 100)]), many("chips", [(14.6, 11.4), (15.3, 10.2, 70)]), p("s/drift_branch", 18.2, 10.7, 10, find="dam"), p("s/drift_branch", 19.3, 10.6, 60, find="dam", after=True),
      # The fence of a field that is a lake now.
      many("fence_post", [(1.4, 6.5, 0), (2.8, 6.3, 20), (4.3, 6.2, 0, 1, -0.15), (5.8, 6.0, 40, 1, -0.3), (7.3, 5.9, 10, 1, -0.45), (8.7, 5.7, 0, 1, -0.6)]),
      p("fence_post", 13.7, 9.3, 0, 1.0, find="post", tip=22), p("gap_dry", 13.7, 9.3, 0, 0.6, 0.012, find="post", after=True), p("fence_post", 14.6, 9.7, 20, 1.0, 0.1, find="post", after=True, tip=88), p("w/cart_wheel", 12.6, 10.3, 20, 1.1, 0.04, tip=84), p("w/iron_scrap", 15.2, 9.3, 0, 0.5, solid=False),
      lilies(("a", 6.4, 8.4, 0), ("b", 8.6, 11.0, 60), ("c", 13.6, 7.4, 20), ("b", 16.4, 7.6, 90), ("b", 4.4, 11.4, 0), ("a", 17.4, 4.0, 130), ("b", 10.4, 4.6, 10)), many("r/life_reed_a", [(5.4, 9.5), (17.4, 10.5, 60), (11.5, 9.6, 90)]), many("r/life_reed_b", [(4.6, 9.8, 30), (9.6, 12.4, 80), (17.7, 6.5)]), many("r/life_rush_a", [(12.5, 11.4), (3.6, 10.6, 60), (15.6, 6.4, 80)]), many("r/life_iris_a", [(7.6, 7.6), (16.6, 9.4, 40)]),
      many("r/life_driftwood", [(6.4, 3.8, 30, 0.7, -0.15), (14.4, 3.0, 100, 0.65, -0.15)], solid=False), moss("drowned_grove", '.:"', "~w", 0.35), scatter("drowned_grove", ["r/mushroom", "r/life_fern_b"], 8, ".", 2),
      lamps=[(17.8, 10.6, 2.0, MIST, 1.0, 5.0), (3.6, 6.8, 1.8, MIST, 0.9, 4.5)], finds=dict(look=(3.0, 6.8), dam=(18.4, 10.6), post=(13.8, 9.5)))

dress("mud_island",
      # As far as people dare to go.
      p("gifts_small", 4.9, 9.5, 0, 1.0), p("doll", 5.4, 9.2, 0, 1.2), many("w/candle_stub", [(4.2, 9.2, 0, 1.6), (5.7, 9.8, 40, 1.5)]), p("w/loaf", 4.3, 9.8, 20, 1.1), p("wreath_flat", 5.6, 8.5, 0, 0.8, 0.02), many("marker_staff", [(2.4, 12.6, 0, 0.9), (2.4, 7.3, 40, 0.9)]),
      p("w/basket_a", 9.7, 8.4, 0, 1.3, find="gifts"), p("w/basket_b", 9.7, 8.4, 40, 1.3, find="gifts", after=True), p("w/bowl_a", 10.3, 9.0, 0, 1.5), p("w/loaf", 9.3, 9.0, 60, 1.0), p("w/carved_toy", 10.4, 8.0, 0, 1.6, 0.02),
      # What it leaves.
      many("bone_a", [(16.2, 7.4, 20), (17.0, 6.9, 90), (14.0, 6.3, 130), (17.8, 7.8, 60)]), many("bone_b", [(16.9, 7.8, 60), (15.0, 7.4, 0), (12.6, 5.6, 80)]), many("r/rooms_skull_ribs", [(16.6, 7.3, 30, 1.3), (13.4, 11.6, 100, 1.3)]), p("r/rooms_skull", 17.3, 7.4, 60, 1.2), p("w/boots", 15.6, 5.6, 40, 1.1), p("s/gilt_corner", 16.4, 7.7, 0, 0.9, find="bones", after=True),
      p("spoil", 15.0, 12.6, 0, 0.7, solid=False), p("w/strongbox", 15.0, 12.5, 30, 0.7, -0.08, find="mud", tip=12), p("dug", 15.0, 12.6, 0, 0.4, 0.2, find="mud", after=True), p("w/strongbox_open", 16.2, 12.7, 20, 0.7, find="mud", after=True), p("s/branch", 16.6, 12.0, 60), p("r/life_wallow", 13.4, 10.6, 10, 0.75, 0.0, solid=False),
      p("r/life_log_old", 18.5, 10.5, 90, 0.72), p("r/mushroom", 18.1, 9.6, 0, 1.6), p("s/scrap_rag", 18.7, 11.6, 0, 1.6, 0.012, find="log", after=True),
      lilies(("a", 7.4, 9.0, 0), ("b", 6.6, 8.4, 60), ("b", 20.4, 12.4, 0), ("c", 13.4, 15.4, 0), ("b", 16.4, 3.4, 90)), many("r/life_reed_a", [(8.6, 11.4), (19.6, 5.4, 60)]), many("r/life_reed_b", [(20.4, 10.4, 30), (9.6, 5.6)]), many("r/life_rush_a", [(3.6, 12.4), (8.4, 7.6, 60), (4.5, 5.6)]),
      scatter("mud_island", ["bone_a", "r/pebble"], 8, ",:", 3), scatter("mud_island", ["moss_patch_0", "moss_patch_1"], 6, ",", 4, y=0.013),
      lamps=[(4.8, 9.8, 1.2, (1.0, 0.75, 0.4), 1.0, 3.5), (15.4, 9.0, 2.6, MIST, 1.0, 6.0)], finds=dict(look=(4.8, 9.6), gifts=(9.7, 8.6), mud=(15.0, 12.4), bones=(16.6, 7.4), log=(18.4, 9.8)), own=[(18, 10)])
