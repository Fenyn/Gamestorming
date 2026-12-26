"""Snow rooms."""
from dress import dress, many, p
from marks import scatter

dress("frozen_lake",
      p("roof_ice", 11.0, 9.5, 6, 0.86, -0.22), p("ice_rim", 11.0, 9.5, 6, 0.86, 0.02, paint="rooms/film_afloat"), many("ice_crack_0", [(6.8, 11.6, 0, 1.2, 0.014), (14.7, 7.6, 120, 1.2, 0.014)]), many("ice_crack_1", [(7.4, 8.4, 40, 1.2, 0.014), (11.4, 6.4, 200, 1.1, 0.015)]),
      # Two holes, two fishers.
      p("ice_hole", 6.4, 6.4, 0, 1.0, 0.013), p("w/loft_stool", 6.4, 5.5, 10, 1.1), p("w/bucket", 5.6, 6.0, find="bucket"), p("catch", 5.6, 6.1, 20, find="bucket", after=True), p("w/blanket_folded", 7.2, 5.6, 30),
      p("ice_hole", 15.3, 11.3, 70, 1.05, 0.013), p("w/loft_stool", 16.3, 11.2, 40, 1.1), p("w/rope_coil", 15.0, 11.9, 0, 0.9, find="line"), p("catch", 14.3, 11.6, 60, find="line", after=True), p("lantern_out", 16.2, 11.9, 0, 1.3),
      p("sled", 13.2, 12.4, 12), p("catch", 13.1, 12.4, 10, 1.2, 0.235), p("w/sack_b", 12.6, 12.3, 0, 0.9, 0.23, find="sled"), p("w/rope_coil", 13.6, 12.5, 20, 0.7, 0.23),
      scatter("frozen_lake", ["r/rooms_drift_a", "r/rooms_drift_b", "r/rooms_drift_c"], 14, "i", y=0.004),
      lamps=[(11.0, 10.6, 1.2, (0.6, 0.85, 1.0), 0.9, 4.0)],
      finds=dict(look=(11.0, 9.6), sled=(12.9, 12.4), line=(15.6, 11.8), bucket=(5.7, 6.0)))

DRIFTS = ["r/rooms_drift_a", "r/rooms_drift_b", "r/rooms_drift_c"]
SNOWY = "rooms/prop_snow"
COLD, FIRE = (0.7, 0.88, 1.0), (1.0, 0.6, 0.28)


def track(*places):
    """Shoe prints: (x, z, turn)."""
    return many("prints", [(x, z, turn, 1, 0.012) for x, z, turn in places])


dress("snowfield",
      # The rider's way back: a staff every few paces, and the bags in between.
      many("marker_staff", [(4.6, 11.6, 0), (7.4, 10.5, 30), (10.6, 11.7, 0), (13.4, 11.5, 20), (13.6, 5.3, 10)]), p("marker_staff", 12.6, 4.4, 0, 1.05),
      p("mail_bag", 6.4, 9.6, 20, find="bag"), p("mail_bag", 6.4, 9.6, 20, (1, 0.55, 1), find="bag", after=True), p("w/paper_rolls", 7.1, 10.0, 60, 1.3, find="bag", after=True), many("mail_bag", [(11.9, 12.2, 110), (14.1, 6.5, 200, 0.95)]), many("w/paper_rolls", [(8.6, 11.0, 20, 1.2), (12.6, 11.7, 80, 1.2), (13.3, 6.0, 140, 1.2)]),
      p("w/blanket_thrown", 13.0, 3.6, 30, 1.0), p("w/boots", 13.7, 3.9, 60, 1.1),
      # The road mark they walked past.
      p("cairn", 10.5, 4.5, 0, 0.72, paint=SNOWY), many("r/rooms_drift_c", [(10.3, 4.9, 0, 1.6), (10.9, 4.8, 60, 1.4), (9.9, 4.5, 90, 1.4)], find="drift"), p("r/rooms_drift_a", 11.3, 5.2, 0, 1.4), p("spoil", 9.7, 5.2, 60, 0.5, paint=SNOWY, find="drift", after=True),
      track((3.9, 10.9, 24), (6.0, 11.0, 4), (9.0, 11.3, 10), (12.2, 12.6, 0), (13.9, 9.2, 80), (13.8, 7.5, 94), (13.2, 4.8, 110)), scatter("snowfield", DRIFTS, 22, y=0.004), scatter("snowfield", ["r/pebble"], 8, ".", 2),
      lamps=[(12.4, 5.2, 2.0, COLD, 0.7, 5.0)], finds=dict(look=(12.7, 4.8), bag=(6.4, 9.8), drift=(10.3, 5.3)))

dress("mountain_pass",
      # What the snow left of the hut.
      p("r/outer_run_side_b", 20.0, 8.5, 0, 0.98, paint="scenery_snow"), p("r/outer_run_low_2", 22.0, 8.5, 0, 0.98, paint="scenery_snow"), many("w/loft_boards", [(21.4, 9.9, 20, 1.2, 0.02), (19.9, 10.0, 100, 1.1, 0.02)]), p("s/drift_branch", 22.4, 10.2, 30, 1.0), many("r/rooms_drift_c", [(20.4, 8.9, 0, 1.6), (22.2, 8.8, 90, 1.4), (23.4, 9.1, 40, 1.5)]),
      p("scorch", 21.2, 9.4, 0, 0.8, 0.012), p("ash", 21.2, 9.4, 0, 0.8, 0.014), p("bedroll", 22.6, 9.5, 80), p("w/pan", 20.6, 9.8, 0), p("w/blanket_folded", 23.6, 10.0, 0), p("t/jug", 20.3, 9.5, 0, 1.3),
      p("r/rooms_snow_woodpile", 24.5, 9.5, 0, 0.95), many("s/scrap_bark", [(24.2, 10.4, 0, 2.2), (25.0, 10.6, 60, 2.2)]), p("lantern_out", 23.7, 10.0, 0, 1.3),
      p("w/strongbox", 26.3, 8.6, -10, 0.86, find="box"), p("w/strongbox_open", 26.3, 8.6, -10, 0.86, find="box", after=True), p("r/rooms_drift_b", 26.3, 8.6, 0, 1.0, 0.4, find="box"),
      # The sled they came with.
      p("sled", 16.6, 9.8, 14, 1.1), many("s/branch", [(16.4, 9.8, 10, 0.8, 0.25), (16.8, 9.9, 20, 0.8, 0.27)]), p("w/sack_a", 17.0, 9.8, 0, 0.8, 0.24, find="wood"), p("w/rope_coil", 15.6, 10.4, 0, 1.0),
      # Something to hold in a wind.
      many("rope_line", [(2.7, 9.22, 0), (5.8, 9.22, 0), (10.6, 9.22, 0)]), many("rope_line", [(17.0, 3.7, 0), (24.0, 3.7, 0)]),
      track((5.4, 6.6, -4), (9.6, 6.4, 4), (13.4, 7.4, -20), (17.2, 8.2, -16), (24.8, 8.4, 60)), scatter("mountain_pass", DRIFTS, 20, y=0.004), scatter("mountain_pass", ["r/pebble", "r/rock"], 10, ".", 2),
      lamps=[(21.6, 9.8, 1.6, COLD, 0.9, 4.5)], finds=dict(look=(24.5, 10.4), wood=(16.8, 10.2), box=(26.0, 8.3)))

dress("snowbound_camp",
      # Six sets of harness, all hung up.
      p("harness_rail", 10.0, 10.5, 0, 0.82), many("w/harness", [(9.2, 11.3, 0, 1.0, 0.05)], tip=80), p("w/bucket", 11.3, 10.7, 0),
      # The fire they fed the goods to.
      p("scorch", 6.0, 8.0, 0, 1.3, 0.012), p("ash", 6.0, 8.0, 0, 1.2, 0.014), many("r/rock", [(6.0 + a, 8.0 + b, t, 0.8) for a, b, t in ((-.75, 0, 0), (-.4, .65, 40), (.4, .65, 90), (.75, 0, 130), (.4, -.65, 170), (-.4, -.65, 220))]), many("w/loft_boards", [(5.1, 9.2, 30, 0.8), (7.2, 9.4, 100, 0.7)]), many("w/iron_scrap", [(6.1, 7.9, 0, 0.5, 0.02)], solid=False), p("w/pan", 6.9, 7.2, 30),
      many("bedroll", [(4.6, 7.0, 80), (4.5, 8.6, 95), (6.0, 6.2, 5), (7.3, 6.4, -20)]), p("w/blanket_thrown", 5.2, 6.4, 40), p("w/boots", 5.4, 7.0, 0, 1.0),
      # The horses.
      many("bone_a", [(10.6, 5.4, 20, 1.2), (11.3, 5.9, 90, 1.2), (12.0, 4.9, 140, 1.2), (10.2, 4.7, 60, 1.1)]), many("bone_b", [(11.0, 4.6, 0, 1.2), (11.9, 5.7, 70, 1.2)]), many("r/rooms_skull_ribs", [(11.4, 5.2, 30, 1.7), (12.5, 5.4, 120, 1.6)]), many("w/horseshoe", [(10.0, 5.6, 20, 1.4), (12.2, 4.3, 100, 1.4)]),
      p("w/sack_b", 5.6, 12.15, 20, 0.85, find="wagon"), p("w/blanket_thrown", 5.7, 12.3, 60, 0.8, find="wagon", after=True),
      p("w/strongbox", 12.5, 6.5, 0, 1.15, find="chest"), p("w/strongbox_open", 12.5, 6.5, 0, 1.15, find="chest", after=True), p("w/paper_rolls", 13.3, 7.3, 0, 1.2),
      track((4.0, 7.8, 0), (8.0, 11.2, 80), (8.6, 4.9, -20)), scatter("snowbound_camp", DRIFTS, 16, y=0.004), scatter("snowbound_camp", ["chips"], 5, ".", 2),
      lamps=[(6.0, 7.8, 0.8, FIRE, 0.8, 3.5), (10.6, 9.0, 2.4, COLD, 0.7, 6.0)], finds=dict(look=(10.0, 11.0), wagon=(5.6, 12.4), chest=(12.5, 7.3)), own=[(12, 6)])

dress("frozen_river",
      # The keeper's corner.
      p("w/barrel_a", 8.5, 8.5, 0, 1.0), p("salt_heap", 7.4, 8.9, 0, 0.62), p("w/broom", 7.9, 8.1, 20, 1.0, 0.0, solid=False), p("s/shovel", 6.7, 9.3, 20), p("w/bucket", 6.4, 8.6, 0), p("w/blanket_folded", 6.0, 9.4, 0),
      p("w/bottles_b", 9.1, 9.3, 0, 1.1, find="barrel"), many("s/lime_floor", [(9.6, 7.4, 20, 1.6, 0.013), (11.4, 6.8, 80, 1.7, 0.013), (13.2, 7.3, 10, 1.6, 0.013), (15.0, 6.7, 60, 1.6, 0.013), (16.4, 7.2, 0, 1.6, 0.013), (7.6, 7.6, 40, 1.8, 0.013)], paint="sewer/film"),
      p("long_pole", 6.4, 5.25, 0, 1.0, solid=False), p("w/rope_coil", 4.4, 5.6, 0, 1.2), p("w/rope_coil", 8.3, 5.7, 40, 1.0),
      # Where people fell.
      many("ice_crack_0", [(11.0, 4.6, 0, 1.2, 0.014), (12.6, 11.3, 100, 1.1, 0.014), (14.5, 8.8, 40, 1.1, 0.014)]), many("ice_crack_1", [(15.2, 4.3, 60, 1.1, 0.014), (10.4, 9.4, 0, 1.1, 0.014)]), p("ice_hole", 15.4, 9.4, 30, 0.9, 0.013), p("w/boots", 14.5, 9.7, 40, 1.0),
      p("mail_bag", 13.5, 4.6, 30, (1.0, 0.7, 1.0), -0.05, find="ice"), p("ice_rim", 13.5, 4.6, 30, 0.5, 0.013, find="ice"), p("ice_hole", 13.5, 4.6, 0, 0.7, 0.013, find="ice", after=True), p("mail_bag", 14.4, 4.9, 80, 0.9, find="ice", after=True),
      scatter("frozen_river", DRIFTS, 10, "i", y=0.004), scatter("frozen_river", DRIFTS, 10, ".", 2, y=0.004), scatter("frozen_river", ["r/pebble"], 8, ".", 3), track((4.6, 7.0, 0), (19.6, 6.9, 4)),
      lamps=[(8.0, 8.0, 1.8, COLD, 0.8, 4.5)], finds=dict(look=(6.4, 5.7), barrel=(8.8, 9.2), ice=(13.5, 4.9)))
