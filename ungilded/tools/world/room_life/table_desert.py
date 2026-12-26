"""Desert rooms."""
from dress import dress, many, p
from marks import scatter

STONES = ["r/rooms_desert_stone_a", "r/rooms_desert_stone_b"]
PRINT = 0.012


def track(*places):
    """Shoe prints: (x, z, turn)."""
    return many("prints", [(x, z, turn, 1, PRINT) for x, z, turn in places])


dress("oasis",
      # The rule, where everybody who drinks has to pass it.
      p("rule_stone", 14.5, 3.5, 0, 1.15), many("w/bowl_a", [(13.7, 4.2, 0, 1.4), (15.3, 4.1, 0, 1.3)]), many("w/candle_stub", [(14.1, 4.15, 0, 1.6), (14.9, 4.1, 40, 1.4)]),
      # The camp that a new caravan takes over each week.
      p("tent_cloth", 4.4, 11.95, 0, 0.98), p("fire_ring", 4.6, 15.0, 0, 1.0, paint="rooms/prop_desert"), many("bedroll", [(2.6, 14.6, 85), (6.7, 15.2, 95), (4.4, 16.7, 4)]), p("w/pan", 5.4, 14.2, 40), many("bale", [(2.3, 12.4, 80, 0.93), (6.7, 12.6, 10, 0.93)]), p("tea_mat", 8.6, 14.6, 20, 0.9), p("w/rope_coil", 6.4, 13.6),
      # Where travellers fill up.
      many("urn_round", [(8.5, 12.4, 0, 0.8), (9.1, 12.9, 60, 0.75)]), p("w/bucket", 7.6, 12.3, 20), p("urn_round", 7.8, 13.1, 0, 0.7), p("w/rope_coil", 8.4, 13.3, 30, 0.8),
      # What somebody put by.
      p("w/sack_b", 10.5, 4.45, 20, 0.95, find="palms"), p("w/blanket_thrown", 10.6, 4.6, 60, 0.9, find="palms", after=True), many("r/rooms_desert_grass_a", [(9.9, 4.2), (11.0, 4.0, 60)]),
      p("sand_heap", 20.6, 12.6, 0, 0.7, find="jar"), p("urn_round", 20.5, 12.55, 0, 0.8, -0.08, find="jar"), p("spoil_sand", 21.5, 12.9, 60, 0.55, find="jar", after=True), p("urn_round", 19.9, 12.9, 30, 0.8, 0.14, find="jar", after=True, tip=84), p("gap_dry", 20.7, 12.4, 0, 0.9, PRINT, find="jar", after=True),
      track((3.9, 9.5, -8), (5.9, 9.9, -14), (11.6, 1.6, 90), (12.2, 3.6, 75), (22.6, 9.6, 6), (6.2, 11.6, -60)), scatter("oasis", STONES, 30), scatter("oasis", ["r/rooms_desert_grass_a"], 9),
      lamps=[], finds=dict(look=(14.5, 4.2), palms=(10.5, 4.6), jar=(20.6, 12.6)))

dress("canyon_pass",
      # The caravan, as the bandits left it.
      p("r/outer_cart", 7.0, 8.85, 8, 0.72), p("broken_axle", 9.0, 9.7, 30, solid=False), p("w/cart_wheel", 8.9, 8.2, 20, 1.2, 0.04, tip=86), p("bale_open", 5.2, 10.4, 25), many("bale", [(8.6, 10.6, 60, 0.93), (4.9, 9.3, 100, 0.93)]), p("w/basket_a", 6.0, 10.7, 0, 1.3), many("urn_smashed", [(9.7, 10.4, 20, 0.8), (4.6, 8.4, 0, 0.8)]),
      p("w/sack_b", 6.6, 10.35, 20, 0.95, find="cart"), p("s/scrap_rag", 6.7, 10.4, 0, 1.6, 0.01, find="cart", after=True), many("s/scrap_rag", [(7.7, 7.4, 0, 1.6, 0.01), (10.2, 9.0, 60, 1.5, 0.01), (3.9, 9.8, 100, 1.5, 0.01)]),
      # The rocks that did it.
      many("r/rooms_desert_rock_b", [(9.6, 7.4, 20, 0.8), (5.3, 7.3, 100, 0.75), (11.3, 9.8, 60, 0.8), (13.4, 9.4, 140, 0.75), (8.0, 6.6, 0, 0.7)]), many("r/rooms_desert_stone_a", [(8.5, 7.3), (6.2, 7.2, 60), (10.4, 8.0, 100), (12.0, 10.6, 80), (14.6, 9.0, 0)]),
      # The next caravan dug these.
      many("cairn", [(10.5, 12.5, 0, 0.62), (12.5, 12.5, 10, 0.62)], paint="rooms/prop_desert"), p("w/bowl_a", 11.5, 12.5, 0, 1.4),
      # Where they waited: a rope down from the ledge.
      many("r/rooms_desert_stone_a", [(13.8, 8.3), (14.5, 8.5, 60, 0.8)]), p("climb_rope", 14.4, 8.05, 0, find="ledge", after=True), p("t/player_pack", 13.7, 8.6, 30, find="ledge", after=True),
      track((2.6, 7.4, -4), (17.0, 9.6, 8), (21.0, 9.2, -4), (26.6, 8.0, 2)), scatter("canyon_pass", STONES, 26, ":"), scatter("canyon_pass", ["crack_0", "crack_1"], 6, ":", 2, y=0.011),
      lamps=[], finds=dict(look=(8.0, 10.5), cart=(6.2, 10.2), ledge=(14.2, 8.4)))

dress("caravan_stop",
      # Tea for four, still warm.
      p("tea_mat", 8.9, 9.6, 10, 1.0), many("w/laundry_bundle_b", [(8.2, 8.7, 0, 0.9), (10.0, 10.1, 60, 0.85)]), p("w/hand_lantern", 7.9, 10.3, 0, 1.3), p("w/pan", 8.0, 9.4, 30),
      # The cart that was half loaded.
      many("bale", [(19.2, 7.4, 20, 0.93), (18.6, 5.3, 80, 0.93), (21.7, 6.8, 95, 0.93), (22.3, 5.6, 10, 0.93)]), p("bale_open", 19.8, 8.5, 160, 0.9), p("w/rope_coil", 21.0, 7.6, 0, 1.1), p("w/basket_a", 18.4, 6.7, 0, 1.3),
      # A trader's box behind the stall.
      p("w/strongbox", 13.6, 5.6, 0, 0.86, find="till"), p("w/strongbox_open", 13.6, 5.6, 0, 0.86, find="till", after=True), p("cloth_rolls", 10.5, 4.6, 10, 0.86), p("w/bowl_set", 14.3, 6.3, 0, 1.3), p("t/jug", 11.8, 6.4, 0, 1.4), p("salt_heap", 5.6, 8.2, 20, 0.8), p("mail_bag", 16.2, 10.8, 20),
      p("s/scrap_straw", 5.2, 13.3, 20, 1.8, 0.01), many("s/scrap_straw", [(3.6, 13.6, 80, 1.7, 0.01), (4.6, 14.2, 10, 1.6, 0.01)]), p("w/rubbish_sack_a", 4.6, 13.3, 30, 0.7, find="hay"), p("w/blanket_thrown", 4.6, 13.4, 60, 0.9, find="hay", after=True), p("w/bucket", 5.9, 12.2, 30),
      many("w/bucket", [(13.4, 9.9, 60), (13.7, 9.1, 0, 0.9)]), p("w/puddle_c", 13.3, 10.4, 0, 1.2, 0.012),
      track((11.0, 9.9, -4), (14.6, 10.6, -2), (17.4, 10.6, 4), (20.0, 10.3, 0), (22.4, 10.2, 3), (22.0, 9.6, -6)), p("w/boots", 10.9, 8.6, 40, 1.1), scatter("caravan_stop", STONES, 22), scatter("caravan_stop", STONES, 10, "_", 2),
      lamps=[(7.9, 10.2, 1.0, (1.0, 0.75, 0.45), 1.2, 3.5)], finds=dict(look=(8.9, 9.8), hay=(4.6, 13.4), till=(13.6, 5.8)))
