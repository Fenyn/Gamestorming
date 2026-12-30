"""Tomb rooms."""
from dress import dress, many, p
from marks import cracks, scatter

LAMP = (1.0, 0.66, 0.32)
DAY = (1.0, 0.9, 0.7)

dress("pyramid_gate",
      # The robbers' month: tent, fire, beds, baskets.
      p("tent_cloth", 3.0, 3.1, 0, (0.8, 0.95, 0.9)), many("bedroll", [(2.5, 3.0, 8), (3.4, 3.1, -10)]), p("fire_ring", 5.8, 4.9), p("w/kettle", 6.4, 5.4, 40, 1.1), many("t/bottle", [(4.9, 5.2, 0, 1.2), (5.1, 5.35, 90, 1.2)]), p("w/game_board", 4.75, 4.6, 20, 1.1), many("bone_b", [(6.6, 4.5, 40, 0.8)]),
      p("w/basket_a", 4.6, 3.4, 0, 1.4, find="basket"), p("w/basket_b", 4.7, 3.5, 40, 1.3, find="basket", after=True), p("w/basket_a", 1.7, 3.2, 0, 1.4), p("w/rope_coil", 5.2, 2.6, 20, 1.6), p("lantern_out", 4.5, 4.1, 0, 1.4), p("w/crate_c", 6.3, 2.6, 5),
      # What they dug out of the doorway.
      p("spoil_sand", 2.5, 12.8, 0, 0.9), p("sand_heap", 7.6, 10.9, 40, 0.75), p("s/shovel", 3.85, 12.4, 30, 1.1), p("w/loft_boards", 9.6, 10.4, 80, 1.0), p("w/barrow", 7.9, 4.3, 200, 0.62),
      many("urn_round", [(4.4, 11.2, 0, 1.2, -0.22)], find="jar"), p("sand_heap", 4.3, 11.0, 0, 0.5, find="jar"), p("urn_smashed", 4.4, 11.2, 0, 1.1, find="jar", after=True), p("sand_heap", 5.1, 11.4, 80, 0.45, find="jar", after=True),
      # They climbed for the eyes.
      p("w/ladder", 19.6, 4.9, 90, 0.95), p("chips", 19.2, 5.4, 0, 0.9), p("chips", 19.4, 11.0, 0, 0.8), p("w/rope_coil", 19.3, 3.6, 60, 1.5), p("w/candle_stub", 19.0, 4.4, 0, 1.6), p("s/shovel", 11.05, 12.55, 80, 1.0),
      many("prints", [(6.6, 6.6, -30, 1, 0.012), (8.3, 7.4, -12, 1, 0.012), (4.8, 7.6, 170, 1, 0.012), (6.4, 9.6, 60, 1, 0.012)]), scatter("pyramid_gate", ["r/rooms_desert_stone_b", "r/rooms_desert_stone_a"], 8, ":"), many("r/rooms_desert_grass_a", [(0.6, 11.4), (2.0, 5.2, 60, 0.8)]), cracks("pyramid_gate", 7), scatter("pyramid_gate", ["chips"], 5),
      many("sand_heap", [(11.3, 2.5, 0, (0.9, 0.5, 0.6)), (12.4, 13.4, 20, (0.9, 0.4, 0.7))]),
      lamps=[(4.6, 4.4, 1.4, (0.8, 0.85, 1.0), 0.8, 4.5), (19.0, 5.0, 1.4, LAMP, 1.6, 5.0), (19.2, 11.0, 1.8, LAMP, 1.0, 5.0)],
      finds=dict(look=(19.5, 5.6), basket=(4.7, 3.7), jar=(4.4, 11.3)))

dress("throne_hall",
      # The way to the king.
      p("carpet_end", 2.69, 8.5, 0, 1, 0.012), many("carpet_a", [(x, 8.5, 0, 1, 0.012) for x in (4.5, 10.5, 16.5)]), many("carpet_b", [(x, 8.5, 0, 1, 0.012) for x in (7.5, 13.5, 19.5)]), many("w/chapel_stand", [(23.2, 6.5, 0, 1.15), (23.2, 10.5, 0, 1.15)]), many("w/candle", [(23.2, 6.5, 0, 1.6, 1.62), (23.2, 10.5, 0, 1.6, 1.62)]),
      # Gifts in rows. The best stand in front.
      p("w/strongbox", 16.5, 3.25, 30, 0.88, find="chest"), p("w/strongbox_open", 16.5, 3.25, 30, 0.88, find="chest", after=True), p("bale", 17.6, 2.95, 6, 0.93), p("bale", 18.7, 3.0, -5, 0.93), p("canopic", 17.0, 2.15, 0, 0.9), p("gifts_small", 18.8, 2.2, 0, 0.95),
      many("w/bowl_b", [(16.5, 1.45, 0, 1.3), (17.0, 1.4, 40, 1.2)]), p("w/loaf", 17.5, 1.45, 20, 1.2), p("w/onion_string", 18.0, 1.45, 90, 1.1, 0.06), p("doll", 18.6, 1.45, 0, 1.0), p("w/carved_toy", 19.1, 1.5, 0, 1.4, find="gifts"), p("w/jar_b", 19.5, 1.4, 0, 1.4),
      # The sweepers' last work, and the sweepers.
      many("w/broom", [(1.12, 4.9, 90, 1.15), (1.12, 5.35, 90, 1.15), (1.14, 5.75, 80, 1.1)]), p("sand_heap", 2.2, 5.4, 0, (0.42, 0.45, 0.42)), p("marker_stones", 4.0, 1.3), many("w/candle_stub", [(3.1, 1.7, 0, 1.6), (4.6, 1.75, 40, 1.5)]), p("w/bowl_a", 3.9, 1.7, 0, 1.4),
      # The basins.
      many("w/puddle_c", [(6.6, 2.4, 0, 1.2, 0.012), (14.4, 2.4, 40, 1.0, 0.012)]), p("w/blanket_folded", 7.5, 1.4, 90, 1.2), p("w/bowl_set", 13.4, 1.5, 0, 1.3), p("w/blanket_folded", 15.5, 1.5, 0, 1.1),
      many("dust", [(12.4, 6.2, 0, 1, 0.012), (6.4, 10.6, 20, 1, 0.012)]), cracks("throne_hall", 9), scatter("throne_hall", ["chips"], 6), scatter("throne_hall", ["r/rooms_desert_stone_b"], 5, ","),
      lamps=[(23.0, 6.6, 2.0, LAMP, 2.6, 6.0), (23.0, 10.4, 2.0, LAMP, 2.6, 6.0), (17.8, 3.4, 2.0, LAMP, 1.4, 5.0), (3.8, 1.9, 0.9, LAMP, 1.2, 4.0)],
      finds=dict(look=(17.7, 3.2), chest=(16.4, 3.2), basin=(6.8, 2.4), gifts=(19.0, 1.8)))

dress("dead_end",
      # The one who dug.
      p("s/tally", 14.02, 5.5, 90, (1.3, 1.3, 1.3), 1.15, paint="sewer/film"), p("s/tally", 14.02, 4.4, 90, (0.9, 1.2, 1), 0.8, paint="sewer/film"), p("gap_dry", 14.7, 5.5, 0, 1.0, 0.012), p("sand_heap", 15.5, 6.4, 20, 0.5), p("s/shovel", 14.1, 6.5, 90, 1.0), p("chips", 15.0, 4.6), p("r/rooms_skull", 15.0, 5.0, 60), p("r/rooms_skull_ribs", 15.3, 5.3, 20), many("bone_a", [(15.6, 5.5, 30), (15.5, 4.9, 80)]),
      p("t/player_pack", 14.6, 3.7, 70, 1.1, find="bones"), p("w/blanket_thrown", 14.8, 3.7, 40, 0.8, find="bones", after=True), p("lantern_out", 15.1, 4.1, 0, 1.4),
      # The one who sat down by the coffin, and the one who ran.
      p("r/rooms_skull", 22.0, 8.9, 200), p("r/rooms_skull_ribs", 21.8, 9.3, 120), many("bone_a", [(22.1, 9.4, 10), (21.6, 9.6, 70)]), p("t/dagger", 22.4, 9.5, 40, 1.4), p("t/bottle", 21.4, 9.1, 0, 1.3), many("w/candle_stub", [(22.4, 7.4, 0, 1.6), (22.3, 9.8, 0, 1.5)]),
      p("r/rooms_skull", 9.0, 11.6, 90), p("bone_b", 9.4, 11.4, 40), p("r/rooms_skull_ribs", 9.6, 11.8, 0), p("w/rope_coil", 10.2, 11.5, 30, 1.5), p("w/boots", 8.6, 11.9, 60, 1.1),
      # Paint on plaster.
      p("chips", 22.6, 8.0, 0, 0.8), p("ash", 22.6, 8.1, 20, 0.9, 0.012), p("chips", 22.4, 8.6, 60, 1.1, find="coffin", after=True), p("ash", 22.4, 8.4, 0, 1.6, 0.013, find="coffin", after=True), p("s/gilt_corner", 23.0, 9.4, 30, 1.0, find="coffin", after=True),
      many("urn_round", [(20.4, 2.4, 0, 1.1), (18.2, 2.5, 60)]), p("urn_smashed", 22.2, 2.6, find="jars", after=True), p("urn_round", 22.2, 2.6, 0, 1.0, find="jars"),
      many("prints", [(6.6, 3.4, 0, 1, 0.012), (7.4, 6.4, 85, 1, 0.012), (7.6, 9.4, 85, 1, 0.012), (12.4, 11.5, 0, 1, 0.012), (16.6, 8.4, 60, 1, 0.012)]), cracks("dead_end", 6), scatter("dead_end", ["chips"], 5), many("dust", [(18.0, 5.4, 60, 1, 0.012)]),
      many("s/web_corner", [(5.02, 2.02, 0, 1.0, 1.8), (15.02, 1.02, 0, 1.2, 1.9)], paint="sewer/film"),
      lamps=[(21.8, 8.4, 1.8, LAMP, 2.0, 6.0), (15.2, 4.6, 1.4, (0.8, 0.85, 1.0), 0.9, 4.0), (6.0, 8.0, 1.8, LAMP, 1.0, 5.0)],
      finds=dict(look=(22.6, 7.4), bones=(14.8, 3.9), coffin=(22.4, 8.8), guard=(6.0, 8.6), jars=(22.0, 2.8)))

dress("embalming_hall",
      # Each table with its jars and its tools.
      many("canopic", [(7.5, 7.6, 0, 0.62), (13.5, 7.6, 0, 0.62), (19.5, 7.6, 0, 0.62), (7.5, 13.6, 0, 0.62), (19.5, 13.6, 0, 0.62)]), many("w/bucket", [(8.6, 8.6, 0, 0.8), (12.6, 14.9, 40, 0.8), (20.6, 14.4, 0, 0.8)]), many("w/tool_roll", [(12.5, 8.5, 20, 1.3), (6.4, 14.6, 80, 1.3)]), many("w/bowl_set", [(14.6, 8.4, 0, 1.3), (20.5, 8.6, 60, 1.3)]),
      many("w/puddle_c", [(13.5, 9.5, 0, 1.1, 0.012), (7.6, 15.4, 50, 1.0, 0.012)]), many("w/blanket_thrown", [(18.4, 8.9, 20, 1.0), (14.7, 14.5, 80, 1.0)]),
      # Linen on one side, salt on the other.
      p("cloth_rolls", 7.4, 2.75, 0, 0.95), p("cloth_rolls", 7.4, 2.75, 0, (0.95, 0.55, 0.95), find="cloth", after=True), p("w/loft_table", 4.6, 3.4, 0, 0.95), p("w/blanket_folded", 4.5, 3.4, 0, 1.1, 0.41), p("w/sewing_box", 4.95, 3.4, 20, 1.1, 0.41), p("bedroll", 8.7, 2.6, 80, 0.9),
      many("salt_heap", [(20.6, 2.7), (21.6, 2.9, 70, 0.85)]), p("w/sack_a", 19.5, 2.5, 0, 1.1), p("w/sack_b", 22.4, 3.4, 40, 1.1), p("w/basket_b", 22.6, 2.6, 0, 1.3), p("ash", 20.4, 3.6, 0, 1.4, 0.012),
      p("canopic", 24.4, 3.5, 0, 0.62), p("urn_tall", 17.6, 2.8, 0, 1.3, find="jar"), p("urn_smashed", 17.6, 2.8, 0, 1.1, find="jar", after=True), p("urn_round", 17.4, 2.3, 0, 1.2),
      # The queue of a plague year.
      p("urn_tall", 4.4, 2.45, 0, 1.3), p("urn_round", 4.75, 2.6, 0, 1.2), many("bier", [(7.5, 17.0, 87), (22.0, 16.5, 2)]), many("w/candle_stub", [(5.9, 16.4, 0, 1.6), (20.7, 16.5, 0, 1.6)]),
      cracks("embalming_hall", 10), scatter("embalming_hall", ["chips"], 6), many("dust", [(10.4, 11.4, 0, 1.1, 0.012), (17.0, 11.8, 15, 1, 0.012)]),
      lamps=[(13.5, 9.6, 2.2, LAMP, 2.0, 6.0), (7.2, 3.6, 1.8, LAMP, 1.6, 5.0), (20.8, 3.6, 1.8, LAMP, 1.6, 5.0), (6.0, 15.8, 1.6, LAMP, 1.0, 5.0)],
      finds=dict(look=(13.5, 9.2), cloth=(7.4, 3.3), jar=(17.6, 3.1)))

dress("collapsed_gallery",
      # The last wall.
      p("mural", 3.1, 2.03, 0, 1.35, 1.98), p("scaffold", 5.1, 2.02, 0, 1.0), p("w/bucket", 4.6, 2.5, 0, 0.7, 1.02), p("w/pot_a", 5.4, 2.5, 0, 1.1, 1.02), p("paint_pots", 6.5, 2.55, 0, 1.2, find="pots"), p("paint_pots", 6.6, 3.1, 60, 1.2, find="pots", after=True), p("r/rooms_sand_rubble", 6.65, 2.3, 30, 0.42),
      p("w/loft_stool", 2.6, 3.4, 0, 1.1), p("paint_pots", 3.2, 2.7, 40, 1.0), p("w/paper_rolls", 2.0, 2.6, 0, 1.2), p("lantern_out", 1.6, 2.5, 0, 1.4), p("w/blanket_thrown", 7.7, 2.6, 30, 1.0), p("t/jug", 8.2, 2.4, 0, 1.2), p("w/loaf", 8.5, 2.6, 0, 1.1), p("w/loft_planks", 9.0, 2.06, 0, 1.1),
      # The fall.
      many("r/rooms_sand_rubble", [(11.6, 8.4, 0, 0.5), (15.8, 10.4, 60, 0.55), (18.4, 7.4, 120, 0.5), (12.4, 7.4, 200, 0.45), (18.6, 9.6, 30, 0.5)]), many("r/rooms_desert_stone_a", [(10.6, 9.4), (14.6, 7.4, 90), (16.4, 9.4, 40), (19.4, 8.6, 10)]), many("w/loft_boards", [(14.5, 10.6, 30, 1.2, 0.1), (11.4, 9.6, 120, 1.1, 0.06)]),
      p("w/strongbox", 12.35, 11.45, 14, 0.85, -0.1, find="rubble"), p("r/rooms_sand_rubble", 12.4, 11.4, 80, 0.45, 0.12, find="rubble"), p("w/strongbox_open", 12.35, 11.45, 14, 0.85, find="rubble", after=True), p("r/rooms_sand_rubble", 13.4, 11.6, 80, 0.5, find="rubble", after=True),
      # The names.
      p("marker_stones", 24.2, 4.35), many("w/candle", [(23.3, 4.8, 0, 1.6), (24.9, 4.8, 0, 1.4)]), many("w/candle_stub", [(23.8, 4.85, 0, 1.6), (25.2, 4.65, 0, 1.4)]), p("w/bowl_a", 24.3, 4.85, 0, 1.5), p("paint_pots", 25.7, 4.6, 0, 0.9), p("wreath_flat", 24.6, 5.2, 0, 0.8, 0.012),
      many("prints", [(20.6, 9.6, 30, 1, 0.012), (22.2, 6.8, 60, 1, 0.012)]), many("dust", [(8.4, 9.4, 0, 1.1, 0.012), (20.4, 11.0, 20, 1, 0.012)]), cracks("collapsed_gallery", 14), scatter("collapsed_gallery", ["chips"], 8),
      lamps=[(3.0, 3.6, 1.8, DAY, 1.6, 5.5), (24.3, 5.2, 1.0, LAMP, 2.2, 5.0), (15.0, 9.0, 2.4, DAY, 1.4, 6.5)],
      finds=dict(look=(3.2, 2.8), pots=(6.5, 3.0), rubble=(12.4, 11.7)), own=[(6, 2)])

dress("processional_crossing",
      # The litter, where the bearers set it down.
      p("litter", 3.95, 9.6), many("w/blanket_folded", [(2.0, 10.6, 20, 1.0), (6.2, 9.4, 80, 1.0)]), p("bale", 3.95, 9.72, 90, (0.6, 0.35, 0.8), 0.84, find="litter"), p("w/blanket_thrown", 4.6, 10.55, 20, 0.9, find="litter", after=True),
      # Halfway, and the arms are tired.
      many("w/bowl_a", [(13.5, 14.3, 0, 1.5), (15.3, 14.4, 0, 1.4), (14.8, 12.6, 0, 1.4)]), many("w/bowl_b", [(14.0, 14.5, 0, 1.5), (13.6, 12.7, 0, 1.4)]), many("w/candle_stub", [(14.4, 14.4, 0, 1.6), (15.4, 13.2, 0, 1.6), (13.5, 13.3, 0, 1.5)]), many("wreath_flat", [(14.6, 14.7, 20, 1.0, 0.012), (13.2, 13.7, 80, 0.9, 0.012)]), p("w/bowl_set", 13.0, 14.6, 0, 1.4, find="bowls"),
      many("r/flowers_red", [(6.4, 12.4, 0, 0.7), (8.7, 13.2, 60, 0.6), (11.2, 12.6, 0, 0.7), (17.2, 13.3, 30, 0.7), (19.6, 12.2, 0, 0.6), (15.4, 9.6, 0, 0.7), (13.6, 5.4, 40, 0.7), (15.3, 17.4, 0, 0.6)]), many("r/flowers_mixed", [(9.8, 13.6, 0, 0.6), (12.6, 7.6, 0, 0.6), (16.2, 15.8, 0, 0.6), (18.6, 13.0, 0, 0.6)]),
      # What they could not carry further.
      p("gifts_small", 24.8, 9.5, -6, 1.0), p("bale_open", 23.4, 9.7, 0, 0.9), p("urn_smashed", 9.4, 16.3), p("urn_tall", 21.2, 9.5), p("canopic", 3.3, 16.2, 180, 1.0), many("urn_round", [(8.6, 16.6), (22.0, 9.35)]), p("w/basket_b", 26.0, 16.3, 0, 1.4), p("doll", 25.6, 9.4, 20, 1.0),
      many("dust", [(8.0, 12.6, 0, 1.2, 0.012), (18.0, 12.9, 0, 1.2, 0.012), (14.4, 9.0, 90, 1.1, 0.012), (14.6, 17.0, 90, 1.1, 0.012)]), cracks("processional_crossing", 12), scatter("processional_crossing", ["chips"], 7),
      lamps=[(4.0, 11.2, 1.8, LAMP, 2.0, 5.5), (14.4, 14.6, 1.0, LAMP, 2.2, 5.0), (24.0, 10.4, 1.8, LAMP, 1.0, 5.0)],
      finds=dict(look=(2.4, 10.4), bowls=(13.4, 14.4), litter=(4.0, 10.5)))
