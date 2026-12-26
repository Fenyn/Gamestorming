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
      p("r/life_bough_shelter", 1.0, 5.45, 90, 0.95), p("w/straw_bed_b", 1.1, 5.5, 95, 0.8), p("bedroll", 1.4, 5.3, 80, 0.9, 0.12, find="shelter"), p("w/hand_lantern", 2.0, 6.1, 0, 1.3), p("w/jar_a", 2.1, 4.8, 0, 1.2), p("scorch", 2.6, 5.0, 0, 0.7, 0.012),
      many("decoy", [(8.4, 8.7, 20, 1.1, 0.01), (9.4, 7.8, 200, 1.1, 0.01), (9.8, 8.9, 100, 1.0, 0.01)]), p("r/life_lily_b", 8.8, 7.3, 0, 0.9, 0.012),
      many("r/life_reed_a", [(7.3, 9.6), (10.8, 9.5, 60), (6.7, 6.4, 120)]), many("r/life_reed_b", [(10.6, 6.3, 30), (7.4, 6.3)]),
      lamps=[(2.0, 5.6, 1.0, (1.0, 0.66, 0.32), 1.4, 4.0)],
      finds=dict(look=(14.5, 8.5), shelter=(1.7, 5.5), knots=(8.5, 11.4), stook=(13.5, 4.5)), own=[(13, 4), (2, 3)])
