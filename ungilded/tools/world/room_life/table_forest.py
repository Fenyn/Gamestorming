"""Forest rooms."""
from dress import dress, many, p
from marks import edges, off, scatter

dress("pond_clearing",
      # The fisher's stage, half on the bank and half over the water.
      p("r/life_stage", 10.3, 5.05, 0, 0.98, 0.05), p("w/bucket", 12.4, 4.4, 30, find="bucket"), p("catch", 12.7, 4.0, 40, find="bucket", after=True), p("w/rope_coil", 8.4, 4.4, 60),
      many("r/life_eel_trap", [(6.7, 3.7, 20), (7.4, 3.3, 200, 0.9)]), p("w/basket_b", 6.0, 3.3), p("t/dagger", 7.3, 4.0, 30),
      p("r/life_eel_trap", 7.5, 5.6, 100, 1.0, -0.12, find="trap"), p("r/life_eel_trap", 7.2, 4.4, 60, find="trap", after=True), p("w/rope_coil", 7.15, 4.9, 0, 0.8, find="trap"),
      p("r/life_log_old", 16.0, 2.45, 0, 0.92), p("scorch", 16.0, 3.7, 0, 1.0, 0.012), p("ash", 16.0, 3.7, 0, 0.9, 0.014), many("r/rock", [(15.5, 3.5, 0, 0.7), (15.7, 4.1, 70, 0.7), (16.4, 4.0, 140, 0.7), (16.5, 3.4, 200, 0.7)]), p("w/pan", 14.9, 3.4, 30), p("r/life_fern_b", 17.6, 2.3),
      p("r/life_lily_a", 11.6, 9.6, 20, 1, 0.01), p("r/life_lily_b", 8.6, 10.4, 80, 1, 0.012), p("r/life_lily_b", 12.0, 7.4, 200, 1, 0.012),
      many("r/life_iris_a", [(6.1, 10.7), (13.4, 11.7, 60), (6.4, 6.6, 120)]), many("r/life_iris_b", [(6.4, 11.1, 40), (13.8, 6.4, 90)]), many("r/life_rush_a", [(13.6, 5.5), (6.3, 7.4, 60), (12.9, 12.2, 200)]), many("r/life_rush_b", [(13.2, 5.2), (5.9, 11.6)]),
      many("r/life_reed_b", [(13.9, 5.0), (6.6, 5.9, 90)]), p("r/life_fern_a", 4.6, 12.6), p("r/life_fern_c", 3.3, 3.4), p("w/mud_track", 12.0, 3.1, 170, (1.0, 1, 0.7), 0.012), scatter("pond_clearing", ["r/flowers_mixed", "r/flowers_red", "r/mushroom"], 10),
      many("s/drift_branch", [(4.6, 13.2, 70, 1.5), (5.2, 13.6, 10, 1.4), (4.9, 12.9, 130, 1.5)], find="wood", trip=True, solid=False), many("r/life_nettle_b", [(17.4, 13.3, 0, 0.8), (17.9, 13.7, 80, 0.75)], find="herbs", trip=True),
      lamps=[], finds=dict(look=(6.8, 3.6), log=(16.0, 2.6), trap=(7.4, 5.5), bucket=(12.4, 4.4), wood=(4.9, 13.2), herbs=(17.6, 13.5)))

GREEN = ["r/life_fern_a", "r/life_fern_b", "r/life_fern_c"]
DAPPLE, DUSK = (0.85, 1.0, 0.75), (0.8, 0.95, 1.0)

dress("hollow_grove",
      p("clawed_trunk", 9.5, 7.5, 0, 1.0, solid=False), many("chips", [(9.2, 8.7), (10.2, 8.5, 60)]), many("s/scrap_bark", [(8.8, 8.8, 0, 2.2), (9.9, 8.9, 60, 2.0), (10.6, 8.1, 100, 2.2)]),
      # A bed for something much too big.
      p("r/life_den_bed", 18.2, 13.1, 10, 1.45), many("s/branch", [(17.0, 13.9, 20, 1.2), (19.4, 12.4, 100, 1.2), (18.4, 14.3, 170, 1.2), (17.2, 12.2, 140, 1.1)]), many("s/drift_branch", [(19.7, 13.6, 70), (17.9, 11.9, 10)]), p("r/rooms_skull_ribs", 19.0, 13.9, 30, 1.4), p("tuft", 18.8, 12.8),
      # The charcoal burners' camp and their last heap, gone cold.
      p("r/life_bough_shelter", 4.0, 12.6, 0, 1.05), p("bedroll", 4.0, 12.9, 85, 0.9, 0.05, find="shelter"), p("w/blanket_thrown", 3.8, 13.5, 30, 0.9, find="shelter", after=True), p("w/ash_heap", 6.7, 13.0, 0, 1.15), p("scorch", 6.7, 13.0, 0, 1.3, 0.012), many("w/coal_sack_b", [(5.6, 13.9, 20), (6.0, 14.3, 80)]), p("s/shovel", 7.6, 13.6, 30), p("w/pan", 3.0, 13.7, 20), p("w/boots", 5.2, 13.1, 40, 1.1),
      # The hollow trunk.
      p("r/life_den_snag", 18.5, 4.35, 0, 0.85, solid=False), p("w/rag_heap", 18.6, 5.6, 0, 0.5, find="hollow", after=True), many("r/mushroom", [(17.6, 5.2, 0, 1.6), (17.8, 5.5, 60, 1.3), (19.4, 5.3, 20, 1.5)]),
      scatter("hollow_grove", GREEN, 10, ".", 1, (0.8, 1.0)), scatter("hollow_grove", ["r/life_leaf_drift"], 6, ".", 2, (0.8, 1.0)), scatter("hollow_grove", ["r/mushroom", "r/flowers_mixed"], 10, ".", 3),
      lamps=[(9.6, 9.4, 2.6, DAPPLE, 1.2, 5.0), (18.0, 12.6, 2.6, DAPPLE, 1.0, 5.0), (5.2, 13.6, 2.2, DAPPLE, 0.8, 4.5)], finds=dict(look=(9.5, 8.5), shelter=(4.0, 13.4), hollow=(18.5, 5.4)))

dress("ruined_shrine",
      # Swept and with flowers from this morning.
      p("w/chapel_altar", 10.5, 4.4, 0, 0.95), many("r/flowers_red", [(10.1, 4.45, 0, 0.7, 1.03), (10.9, 4.4, 80, 0.7, 1.03)]), p("w/jar_a", 10.5, 4.45, 0, 1.0, 1.03), many("w/candle_stub", [(9.7, 5.05, 0, 1.5), (11.3, 5.05, 60, 1.5)]), p("wreath_flat", 9.5, 5.4, 0, 1.0, 0.02),
      p("w/broom", 13.9, 5.15, 0, 1.1), p("w/basket_a", 14.4, 5.5, 0, 1.3), p("r/life_leaf_drift", 17.0, 12.4, 20), p("w/blanket_folded", 10.5, 6.3, 0, 1.0, 0.0),
      p("r/life_slabs_lifted", 12.3, 5.6, 10, 0.55, find="altar", after=True), p("w/strongbox_open", 12.4, 5.5, 0, 0.6, find="altar", after=True), p("r/life_slabs_loose", 12.3, 5.6, 10, 0.6, find="altar"),
      # The roof, where it fell.
      p("r/outer_column_broken", 8.9, 13.45, 0, 0.92), many("r/life_tiles", [(11.6, 12.4, 20, 0.9), (6.5, 9.6, 80, 0.8)]), many("r/life_tile_heap", [(13.6, 13.2, 0, 1.0), (6.1, 8.0, 90, 0.9)]), many("r/outer_step_stone", [(11.3, 13.9, 30, 0.7), (18.6, 9.0, 80, 0.7)]), many("r/rooms_rubble", [(7.8, 12.3, 0, 0.9), (18.6, 7.2, 60, 0.9)]),
      # Ivy over a column, and what is behind it.
      p("r/life_ivy_a", 6.5, 7.05, 0, 0.8), p("r/life_ivy_b", 17.5, 11.02, 0, 0.9), p("r/life_ivy_b", 13.4, 5.02, 0, 0.7), p("s/gilt_corner", 6.7, 7.6, 20, 1.2, find="ivy", after=True),
      scatter("ruined_shrine", ["moss_patch_0", "moss_patch_1"], 9, "_", y=0.013), scatter("ruined_shrine", ["crack_0", "crack_1"], 7, "_", 2, y=0.011), scatter("ruined_shrine", ["chips"], 6, "_", 3), scatter("ruined_shrine", GREEN, 9, ".", 4), scatter("ruined_shrine", ["r/flowers_red", "r/flowers_mixed"], 14, ".", 5),
      lamps=[(10.5, 5.6, 2.8, DAPPLE, 2.0, 5.5), (15.0, 9.0, 3.2, DAPPLE, 1.0, 6.0)], finds=dict(look=(9.8, 5.3), altar=(12.3, 5.7), ivy=(6.5, 7.5)), own=[(10, 4)])

dress("beast_den",
      p("r/life_den_bed", 16.9, 6.7, 10, 1.15), p("r/life_den_apron", 16.6, 8.2, 90, 0.7, 0.01), p("tuft", 16.4, 6.4), p("s/scrap_rag", 17.3, 6.9, 40, 1.8, 0.2), p("dug", 16.9, 6.7, 90, 0.6, 0.18, find="bed", after=True), many("s/gilt_corner", [(16.6, 7.0, 0, 0.8, 0.2)], find="bed", after=True),
      # Kills.
      p("r/life_deer_bones", 16.9, 11.4, 5, 0.85), many("bone_a", [(15.6, 10.7, 20), (17.9, 10.4, 80), (13.0, 6.2, 130), (17.7, 8.6, 60)]), many("bone_b", [(15.0, 11.6, 60), (18.2, 9.4, 10), (14.6, 7.9, 100)]), many("r/rooms_skull_ribs", [(18.0, 11.9, 30, 1.3), (16.0, 9.4, 100, 1.3)]), p("w/boots", 14.9, 6.0, 60, 1.1), p("w/horseshoe", 15.9, 10.2, 40, 1.4), p("s/gilt_corner", 17.4, 10.5, 30, 0.9, find="bones", after=True),
      p("w/blanket_thrown", 13.2, 10.6, 30, 1.25), p("s/scrap_rag", 12.4, 10.1, 60, 1.8, 0.01), p("t/dagger", 13.9, 10.9, 60, 1.3),
      p("t/player_pack", 17.4, 4.5, 60, 1.0, find="cloak"), p("w/blanket_thrown", 17.4, 4.6, 100, 0.8, find="cloak", after=True), p("s/scrap_rag", 16.8, 4.9, 10, 1.6, 0.01),
      # Out of the wood and across to the bed.
      many("r/life_den_drag", [(6.8, 8.6, 6, 1.0, 0.012), (10.6, 8.3, 2, 1.0, 0.012), (14.2, 7.6, 14, 0.9, 0.012)]), many("s/drag_shreds", [(9.0, 8.4, 84, 0.9, 0.013)]),
      scatter("beast_den", GREEN, 7), scatter("beast_den", ["s/branch", "s/drift_branch"], 7, ".", 2), scatter("beast_den", ["r/mushroom", "r/pebble"], 12, ".", 3),
      lamps=[(16.4, 7.4, 2.4, DAPPLE, 1.3, 5.0), (13.4, 10.4, 2.4, DAPPLE, 0.9, 4.5)], finds=dict(look=(13.2, 10.5), cloak=(17.4, 4.7), bed=(16.6, 6.9), bones=(16.6, 10.5)))

dress("sunken_lane",
      # The cart that closed it.
      p("r/life_cart", 12.5, 5.35, 3, 0.66), p("broken_axle", 10.5, 6.3, 60, 1.0, solid=False), p("w/cart_wheel", 14.2, 6.4, 20, 1.2, 0.04, tip=86), p("w/strongbox", 12.6, 6.6, 8, 0.8, find="cart"), p("w/strongbox_open", 12.6, 6.6, 8, 0.8, find="cart", after=True), p("w/basket_a", 13.5, 6.7, 0, 1.2), p("w/sack_b", 11.5, 6.6, 20, 0.85), p("s/drift_branch", 15.2, 6.4, 30, 0.8),
      many("r/life_ruts_a", [(6.0, 7.0, 2, 1, 0.012), (13.9, 8.0, -4, 1, 0.012), (21.6, 8.2, 0, 1, 0.012)]), many("r/life_ruts_b", [(9.9, 7.4, -6, 1, 0.012), (17.8, 8.2, 0, 1, 0.012)]), p("w/puddle_c", 8.4, 7.9, 0, 1.0, 0.014), p("r/life_puddle_b", 20.0, 9.2, 0, 0.8, 0.014),
      # A saint of the road, with the bank cut back for it.
      p("r/life_shrine", 17.5, 6.45, 0, 0.82), many("w/candle_stub", [(17.1, 7.2, 0, 1.5), (18.0, 7.15, 40, 1.4)]), p("r/flowers_red", 17.9, 7.4), p("wreath_flat", 16.9, 7.5, 0, 0.9, 0.02), p("s/scrap_rag", 17.6, 7.5, 40, 1.4, 0.012, find="shrine", after=True),
      # Roots the lane cut bare.
      many("s/vault_roots", [(19.8, 7.04, 0, (1.3, 0.55, 1)), (22.4, 7.04, 0, (1.4, 0.55, 1)), (25.2, 7.04, 0, (1.2, 0.5, 1))]), many("r/life_fern_b", [(20.8, 7.4), (23.6, 7.4, 60), (9.6, 5.4, 20)]), many("r/life_leaf_drift", [(24.0, 7.5, 0, 0.9), (5.6, 5.3, 10, 0.9), (15.6, 9.6, 170, 0.9)]),
      many("r/rock", [(10.4, 9.0), (13.2, 9.2, 60), (19.0, 9.6, 20), (7.2, 5.4, 80)]), scatter("sunken_lane", GREEN, 8, "."), scatter("sunken_lane", ["r/mushroom", "r/flowers_mixed"], 12, ".", 2), scatter("sunken_lane", ["r/pebble"], 16, ":", 3),
      lamps=[(12.4, 7.0, 2.2, DAPPLE, 1.3, 5.0), (17.5, 7.8, 1.6, (1.0, 0.8, 0.5), 1.0, 3.5)], finds=dict(look=(8.3, 7.0), shrine=(17.4, 7.3), cart=(12.6, 6.8)))

dress("woodcutters_yard",
      # Dinner, left at noon.
      p("r/life_log_old", 9.5, 7.45, 0, 0.72), p("w/meal", 9.2, 7.45, 0, 1.2, 0.48), p("w/loaf", 9.9, 7.4, 30, 1.1, 0.48), p("t/jug", 10.2, 8.1, 0, 1.4), p("w/mug_a", 8.5, 8.0, 0, 1.4), p("w/mug_b", 8.8, 8.2, 0, 1.4, 0.05, tip=88), many("w/loft_stool", [(10.8, 7.7, 0, 1.1)]), p("w/loft_stool", 7.8, 8.5, 70, 1.1, 0.16, tip=88), p("w/blanket_thrown", 11.4, 8.5, 20, 0.9),
      p("w/strongbox", 14.5, 9.5, 0, 1.15, find="chest"), p("w/strongbox_open", 14.5, 9.5, 0, 1.15, find="chest", after=True), p("w/rope_coil", 13.6, 9.8, 0, 1.1),
      p("w/sack_b", 12.4, 8.3, 20, 0.8, find="logs"), p("s/scrap_bark", 12.4, 8.3, 20, 2.4, 0.012, find="logs", after=True),
      many("w/mud_track", [(6.6, 9.4, 10, 0.9, 0.012), (12.6, 10.2, 170, 0.9, 0.012)]), many("s/scrap_bark", [(8.2, 9.3, 0, 2.4), (6.3, 8.4, 60, 2.2), (10.2, 6.3, 100, 2.4), (13.6, 8.2, 20, 2.2), (5.2, 9.9, 130, 2.4), (9.4, 10.2, 40, 2.2)]), many("chips", [(8.8, 6.5), (6.8, 5.8, 60), (12.0, 5.4, 100)]),
      many("s/branch", [(4.2, 11.4, 20), (15.8, 5.3, 80), (7.6, 12.6, 140)]), scatter("woodcutters_yard", ["s/scrap_bark", "s/scrap_straw"], 24, ":", 1, (1.5, 2.3)), scatter("woodcutters_yard", GREEN, 5), scatter("woodcutters_yard", ["r/mushroom", "r/flowers_mixed"], 9, ".", 2),
      p("w/wood_stack", 5.6, 12.6, 20, 1.3, find="wood", trip=True, solid=False), p("r/life_beams", 14.4, 5.6, 0, 0.55, find="beams", trip=True, solid=False), many("r/life_nettle_a", [(1.4, 13.4, 0, 0.85), (1.9, 13.0, 90, 0.75)], find="herbs", trip=True),
      lamps=[(9.6, 8.2, 2.6, DAPPLE, 1.6, 5.5), (14.2, 9.8, 2.2, DAPPLE, 0.8, 4.0)], finds=dict(look=(9.4, 8.2), logs=(12.4, 8.5), chest=(14.3, 9.8), wood=(5.6, 12.9), beams=(14.4, 5.9), herbs=(1.6, 13.2)), own=[(9, 7), (14, 9)])

dress("old_graveyard",
      # Dug this week.
      p("grave_new", 18.6, 14.0, 0, 1.0, solid=False), p("s/shovel", 20.1, 14.4, 30, 1.05), p("fence_post", 17.3, 13.9, 0, 0.75), p("wreath_flat", 18.0, 14.9, 0, 0.8, 0.02), p("w/boots", 20.3, 13.7, 60, 1.0), p("dug", 19.2, 14.1, 0, 0.55, 0.3, find="grave", after=True), p("w/carved_toy", 19.0, 14.9, 40, 1.8, 0.02, find="grave", after=True),
      # The wall that nobody mends.
      many("r/life_field_wall_c", [(2.1, 13.4, 90, 0.8), (2.0, 14.9, 80, 0.78)]), many("r/rock", [(3.3, 14.2), (3.0, 12.7, 60), (1.2, 12.6, 20)]), p("r/life_nettle_a", 1.2, 14.3), p("w/rag_heap", 3.2, 13.6, 20, 0.6, find="wall", after=True),
      p("dead_weed", 5.5, 14.2, 0, 0.8, find="flowers"), p("wreath_flat", 5.4, 14.3, 0, 1.0, 0.02, find="flowers"), p("dead_weed", 5.9, 14.7, 70, 0.8, find="flowers", after=True), many("dead_weed", [(3.5, 8.2, 0, 0.7), (14.5, 8.2, 40, 0.7), (5.5, 6.2, 80, 0.7)]),
      # The rich family.
      p("w/chapel_gifts", 11.4, 3.4, 0, 0.9), many("w/candle_stub", [(10.6, 3.3, 0, 1.5), (12.4, 3.3, 30, 1.4)]), p("r/life_leaf_drift", 13.2, 3.3, 0, 0.9), p("w/broom", 9.6, 3.2, 90, 1.0, solid=False),
      many("r/life_leaf_drift", [(8.4, 12.6, 20), (15.6, 8.6, 160), (4.0, 9.0, 0, 0.9)]), many("r/life_bramble_a", [(19.8, 8.4, 0, 0.8), (1.2, 6.4, 60, 0.7)]), scatter("old_graveyard", GREEN, 8), scatter("old_graveyard", ["r/mushroom", "r/flowers_mixed"], 10, ".", 2), scatter("old_graveyard", ["r/pebble"], 14, ":", 3),
      lamps=[(18.6, 14.2, 2.4, DUSK, 1.3, 5.0), (11.5, 4.2, 1.4, (1.0, 0.75, 0.45), 0.9, 4.0), (5.0, 14.0, 2.4, DUSK, 0.7, 4.5)], finds=dict(look=(17.6, 14.5), grave=(19.7, 14.0), wall=(3.0, 13.6), flowers=(5.5, 14.5)))
