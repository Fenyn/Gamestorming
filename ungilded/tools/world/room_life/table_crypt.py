"""Crypt rooms."""
from dress import dress, many, p
from marks import cracks, moss, scatter

CANDLE = (1.0, 0.62, 0.28)
TABLE = 23.05

dress("burial_hall",
      p("r/rooms_rubble", 4.0, 12.3, 20, 1.2, find="rubble", trip=True, solid=False),
      # The burst coffin, its lid, and the trail to the south door.
      p("coffin_burst", 7.0, 5.5, 8), p("lid_thrown", 5.35, 6.6, 34), p("chips", 7.9, 6.2), p("ash", 7.0, 6.35, 0, 1.3, 0.012), p("bone_a", 7.35, 6.6, 60),
      many("dust", [(8.2, 7.75, -42, 1.1, 0.012), (9.75, 9.1, -40, 1.1, 0.012), (11.1, 10.7, -62, 1.05, 0.012), (11.75, 12.6, -80, 0.95, 0.012)]),
      many("bone_a", [(8.7, 8.05, 20), (10.5, 9.55, 150, 0.9)]), many("bone_b", [(9.5, 9.0, 100), (11.6, 11.9, 10, 0.9)]), p("r/rooms_skull", 11.0, 10.9, 40, 0.9),
      # The family's stone and the table under it.
      p("monument", TABLE, 0.3, back=True), p("offering_table", TABLE, 1.12, size=0.95, back=True), p("w/bowl_a", TABLE - .45, 1.17, 0, 1.5, 0.72, back=True), p("w/chapel_gifts", TABLE + .52, 1.12, 0, 0.7, 0.72, back=True),
      p("w/herb_bundle_a", TABLE, 1.07, 90, 1, 0.74, back=True), p("wreath_flat", TABLE - .75, 1.62, 10, y=0.02, back=True), p("wreath_flat", TABLE - .95, 0.52, 0, 0.9, 0.24, back=True),
      many("w/candle", [(TABLE - .72, 1.0, 10, 1.5, 0.72), (TABLE - .6, 1.32, 80, 1.1, 0.72), (TABLE + .28, 0.97, 30, 1.3, 0.72), (TABLE + .78, 1.3, 60, 1.6, 0.72), (TABLE + .95, 1.5, 0, 1.7), (TABLE + .3, 1.6, 0, 1.4), (TABLE - .3, 1.66, 0, 1.2)], back=True),
      many("w/candle_stub", [(TABLE - 1.0, 1.55, 0, 1.6), (TABLE + .6, 1.72, 90, 1.5)], back=True),
      # Broken family coffins against the front wall, low.
      p("r/rooms_coffin_broken", TABLE, 0.6, 4, front=True), p("r/rooms_coffin_open", TABLE, 1.5, -5, front=True),
      p("niche", 1.02, 4.5, 90), p("niche_casket", 1.02, 4.5, 90, find="niche"), p("chips", 1.9, 5.0, 0, 0.7), p("earth_fall", 1.0, 11.0, 90, 0.85), p("chips", 2.8, 10.6, 40, 0.8),
      p("column_cracked", 5.5, 3.5, 35),
      # The coffin nobody has opened, and a couple laid together.
      p("c/rooms_crypt_coffin_great", 12.0, 9.5, 0, 0.95, find="coffin"), p("r/rooms_coffin_open", 12.0, 9.5, 0, 1.3, find="coffin", after=True), p("lid_thrown", 11.9, 10.45, 8, 0.85, find="coffin", after=True),
      p("wreath_flat", 11.5, 10.0, 0, 0.9, 0.05),
      # Two couples, each side by side.
      p("r/rooms_coffin_open", 16.55, 5.5, 90, mt=90), p("c/rooms_crypt_coffin_great", 17.45, 5.5, 90, 0.72, mt=90), p("w/bowl_a", 16.5, 6.45, 0, 1.4), p("w/herb_bundle_b", 17.4, 6.4, 60, 1, 0.05), p("w/candle_stub", 17.0, 6.5, 0, 1.4),
      many("c/rooms_crypt_coffin_great", [(16.55, 9.5, 90, 0.72), (17.45, 9.5, 90, 0.72)], mt=90), p("wreath_flat", 17.0, 10.45, 0, 0.8, 0.02), p("w/candle_stub", 16.4, 10.4, 0, 1.4),
      # The nooks: a couple upright at each end, their household's ashes between them.
      many("r/rooms_coffin", [(x, 0.5) for x in (4.5, 6.5, 18.5, 20.5)], back=True), many("r/rooms_urns", [(9.5, 0.5), (15.5, 0.5)], back=True),
      many("r/rooms_coffin", [(x, 0.5) for x in (18.5, 20.5)], front=True), many("r/rooms_urns", [(9.5, 0.5), (15.5, 0.5)], front=True), p("r/rooms_coffin_broken", 4.5, 0.5, 90, 0.5, front=True), p("urn_round", 6.4, 0.5, 0, 1.0, front=True), p("urn_tall", 6.7, 0.4, 0, 1.0, front=True),
      # The servants' urns.
      p("urn_shelf", 8.0, 0.05, back=True, size=0.92), p("urn_shelf", 17.0, 0.05, back=True), p("urn_round", 8.65, 0.75, 0, 0.9, back=True), p("urn_tall", 18.1, 0.4, back=True), p("urn_round", 17.9, 0.75, 0, 0.8, back=True),
      p("urn_smashed", 7.5, 0.9, back=True), p("ash", 7.6, 0.95, y=0.012, back=True), p("urn_smashed", 17.0, 0.8, 90, back=True), p("ash", 16.8, 0.9, 70, 1.1, 0.012, back=True),
      many("s/web_corner", [(3.02, 0.02, 0, 1.3, 1.95), (12.02, 0.03, 0, 1.0, 1.4)], back=True, paint="sewer/film"),
      p("s/worn_path", 1.0, 7.5, 0, (1.0, 1, 1.7), 0.008, paint="sewer/film"), p("s/worn_path", 20.8, 7.5, 180, (1.0, 1, 1.7), 0.007, paint="sewer/film"),
      cracks("burial_hall", 7), many("gap_dry", [(19.5, 11.5, 0, 1, 0.011), (3.5, 8.5, 90, 1, 0.011)]), p("chips", 19.0, 11.1, 0, 0.9),
      lamps=[(TABLE, 1.9, 1.75, CANDLE, 3.4, 7.0, dict(back=True)), (2.0, 4.6, 1.2, (0.7, 0.85, 1.0), 0.8, 3.5)],
      finds=dict(look=(5.5, 6.6), niche=(1.5, 4.5), coffin=(11.5, 9.5), rubble=(4.0, 12.3), urns=(17.0, 0.8, dict(back=True))), own=[(6, 5), (11, 9), (16, 5), (17, 5), (16, 9), (17, 9), (5, 3)] + [(x, z) for x in (4, 6, 9, 15, 18, 20) for z in (1, 13)], tidy=True)

PALE = (0.7, 0.85, 1.0)

dress("catacombs",
      p("r/rooms_rubble", 3.5, 3.3, 70, 1.2, find="rubble", trip=True, solid=False),
      # Four stacks of the monks' own, and the one that still has a visitor.
      p("bone_shelf", 10.02, 4.0, 90), p("bone_shelf", 10.02, 7.0, 90), p("bone_shelf", 19.02, 5.0, 90, find="shelf"), p("bone_shelf", 19.02, 5.0, 90, find="shelf", after=True), p("bone_shelf", 6.02, 13.0, 90),
      many("w/candle", [(19.95, 4.5, 0, 1.6), (20.0, 5.6, 40, 1.2), (19.8, 5.95, 0, 1.4)]), many("w/candle_stub", [(20.1, 4.9, 0, 1.6), (19.8, 4.1, 70, 1.5)]), p("wreath_flat", 20.2, 5.2, 80, 1.0, 0.02), p("wreath", 19.53, 5.0, 90, 0.8, 1.35), p("r/flowers_red", 20.4, 4.5, 0, 0.8), p("bone_b", 19.85, 5.4, 20, 0.9, find="shelf", after=True),
      # The monk who kept order: desk, case, ladder.
      p("w/notes_table", 16.5, 11.5, 0, 1.0), p("w/paper_rolls", 16.75, 11.4, 20, 1.0, 0.53), p("w/candle", 16.15, 11.35, 0, 1.6, 0.53), p("w/loft_stool", 16.5, 12.4, 20, 1.1), p("w/strongbox", 15.4, 11.4, 0, 0.8, find="case"), p("w/strongbox_open", 15.4, 11.4, 0, 0.8, find="case", after=True),
      p("w/ladder", 10.35, 5.5, 90, 0.8, solid=False), many("w/candle_stub", [(10.6, 8.5, 0, 1.6), (10.75, 8.75, 50, 1.4)]), p("w/basket_b", 10.7, 2.6, 0, 1.2), many("bone_a", [(10.7, 2.55, 20, 0.9, 0.16), (10.72, 2.65, 70, 0.9, 0.18)]), p("w/broom", 10.12, 8.9, 90, 1.1),
      p("s/loose_bricks", 14.7, 13.4, 90, find="bricks"), p("s/rat_hole", 14.0, 12.6, 90, 0.8, find="bricks", after=True), p("s/loose_bricks", 15.0, 13.3, 60, find="bricks", after=True),
      p("urn_smashed", 2.4, 5.6), p("ash", 2.5, 5.7, 30, 1.2, 0.012), many("urn_tall", [(3.6, 5.2), (20.4, 13.2, 60, 0.9)]), many("urn_round", [(3.4, 5.6), (20.6, 12.7, 0, 0.9), (13.3, 1.4)]), p("r/rooms_skull_pile", 1.6, 12.2, 30), p("r/rooms_skull_pile", 12.5, 2.5, 200, 0.9), p("bone_b", 1.9, 12.8, 100),
      many("dust", [(11.8, 5.5, 85, 1.0, 0.012), (6.6, 8.4, 0, 1.0, 0.012), (13.6, 9.0, 95, 1.0, 0.012), (20.3, 9.2, 60, 0.9, 0.012)]), cracks("catacombs", 9), many("gap_dry", [(12.5, 6.5, 0, 1, 0.011), (5.5, 7.5, 90, 1, 0.011)]), scatter("catacombs", ["chips", "bone_a", "bone_b"], 12),
      lamps=[(20.1, 5.0, 1.0, CANDLE, 2.6, 5.5), (16.3, 11.8, 1.2, CANDLE, 2.4, 5.5), (10.9, 8.2, 0.8, CANDLE, 1.5, 4.5), (3.0, 7.0, 1.6, PALE, 0.7, 4.5)],
      finds=dict(look=(10.5, 7.0), shelf=(19.7, 5.0), case=(15.4, 11.6), bricks=(14.6, 13.3), rubble=(3.5, 3.3)), own=[(16, 11), (6, 13)], tidy=True)

dress("crypt_stair",
      p("r/rooms_rubble", 14.2, 7.4, 10, 1.2, find="rubble", trip=True, solid=False),
      # The turn: the porter's bench and the bier the coffin rested on.
      p("t/tavern_bench", 9.85, 4.3, 0, (1.0, 1.2, 1.2)), p("w/blanket_folded", 9.45, 4.3, 10, 1.0, 0.38, find="bench"), p("t/tankard", 10.25, 4.3, 40, 1.2, 0.38), p("w/candle_stub", 10.4, 4.75, 0, 1.6), p("w/blanket_thrown", 9.6, 4.9, 20, 0.8, find="bench", after=True), p("w/broom", 9.05, 4.1, 0, 1.1),
      p("bier", 12.5, 4.5), p("w/herb_bundle_a", 12.2, 4.5, 80, 1.1, 0.64), p("w/candle_stub", 13.6, 4.7, 0, 1.6), p("wreath", 12.3, 4.03, 0, 1.0, 1.35),
      # What people left who went no further.
      many("wreath", [(2.5, 12.04, 0, 1.0, 1.1), (6.5, 9.04, 0, 1.0, 1.2)]), many("wreath_flat", [(2.3, 12.6, 20, 1.0, 0.01), (2.75, 12.85, 100, 0.9, 0.015)], find="wreaths"), p("wreath_flat", 2.9, 13.1, 60, 0.9, 0.01, find="wreaths", after=True), p("wreath_flat", 6.4, 9.8, 0, 0.9, 0.01), p("w/bowl_a", 2.0, 12.4, 0, 1.4), p("w/bowl_b", 6.75, 9.4, 0, 1.3),
      many("w/candle_stub", [(2.6, 12.35, 0, 1.6), (2.05, 12.9, 40, 1.4), (6.2, 9.4, 0, 1.6), (6.9, 9.75, 30, 1.4)]), many("w/candle", [(2.9, 12.4, 0, 1.5), (6.5, 9.3, 20, 1.5)]), p("r/flowers_red", 6.7, 10.0, 0, 0.7), p("r/flowers_mixed", 2.0, 13.1, 0, 0.7),
      # The far chamber, where the dead went in.
      p("lid_thrown", 5.7, 5.2, 80, 0.9), p("urn_tall", 1.4, 3.6), p("urn_round", 1.5, 4.2, 0, 0.9), p("r/rooms_skull", 5.9, 3.7, 30), p("bone_b", 5.5, 3.5, 60), many("dust", [(3.6, 4.4, 80, 1, 0.012), (9.6, 15.4, 10, 1.0, 0.012), (6.6, 15.7, 80, 0.9, 0.012)]),
      many("s/web_corner", [(8.02, 4.02, 0, 1.2, 1.7), (1.02, 12.02, 0, 1.0, 1.6)], paint="sewer/film"), cracks("crypt_stair", 7), scatter("crypt_stair", ["chips"], 7), many("gap_dry", [(11.5, 14.5, 0, 1, 0.011)]),
      lamps=[(10.3, 5.0, 1.1, CANDLE, 2.4, 5.5), (2.6, 12.9, 0.9, CANDLE, 2.0, 4.5), (6.5, 9.9, 0.9, CANDLE, 2.0, 4.5), (3.4, 3.4, 1.8, PALE, 0.8, 4.5)],
      finds=dict(look=(7.5, 10.2), wreaths=(2.5, 12.7), bench=(9.5, 4.6), rubble=(14.2, 7.4)), tidy=True)

dress("sealed_tomb",
      p("r/rooms_rubble", 10.2, 10.1, 30, 1.2, find="rubble", trip=True, solid=False),
      # The meal, laid for one.
      p("offering_table", 6.0, 1.42), many("w/bowl_a", [(5.4, 1.35, 0, 1.6, 0.75), (6.6, 1.5, 0, 1.5, 0.75)]), p("w/bowl_b", 6.05, 1.3, 0, 1.6, 0.75), p("t/jug", 5.65, 1.25, 30, 1.3, 0.75), p("t/court_candlestick", 6.3, 1.25, 0, 1.2, 0.75), p("t/court_candlestick", 5.15, 1.45, 0, 1.2, 0.75),
      many("ash", [(5.4, 1.35, 0, 0.24, 0.83), (6.6, 1.5, 50, 0.24, 0.82), (6.05, 1.3, 20, 0.26, 0.83)]), p("w/bowl_a", 6.7, 2.3, 0, 1.5), p("ash", 6.8, 2.4, 0, 0.7, 0.012),
      # Food and drink for the road.
      many("urn_tall", [(2.4, 1.35), (2.75, 1.5, 40, 1.1), (3.3, 1.3, 80), (8.5, 1.35), (9.3, 1.45, 60, 1.05)]), many("urn_round", [(3.05, 1.7), (8.9, 1.5, 0, 1.1)]), p("urn_round", 2.45, 1.85, 0, 1.0, find="jars"), p("urn_smashed", 2.45, 1.95, 0, find="jars", after=True),
      # The lord is not alone now.
      p("lid_thrown", 5.3, 6.75, 12, 0.95, find="coffin", after=True), p("chips", 6.2, 6.4, 0, 1, find="coffin", after=True),
      many("w/candle_stub", [(5.4, 8.6, 0, 1.6), (8.6, 8.6, 60, 1.6), (5.4, 3.4, 0, 1.6), (8.6, 3.4, 90, 1.6)]), p("wreath_flat", 6.6, 5.5, 90, 1.0, 0.02), p("w/herb_bundle_b", 6.7, 5.0, 30, 1.1, 0.03),
      # One slab was cut to lift.
      p("r/life_slabs_loose", 2.6, 9.4, 8, 0.7, find="slab"), p("gap_dry", 2.5, 9.4, 0, 1.0, 0.012, find="slab", after=True), p("r/life_slabs_loose", 3.5, 9.7, 30, 0.7, find="slab", after=True),
      p("chips", 9.8, 2.3, 0, 0.8), many("s/web_corner", [(1.02, 1.02, 0, 1.3, 1.9)], paint="sewer/film"), many("dust", [(3.6, 5.6, 0, 1.1, 0.012), (4.0, 8.0, 70, 0.9, 0.012)]), cracks("sealed_tomb", 4), scatter("sealed_tomb", ["chips"], 4),
      lamps=[(6.0, 2.2, 1.6, CANDLE, 1.8, 5.0), (7.0, 6.0, 2.0, PALE, 1.4, 5.5)],
      finds=dict(look=(6.0, 1.7), coffin=(5.5, 6.2), jars=(2.5, 1.8), statue=(10.3, 2.2), slab=(2.6, 9.4), rubble=(10.2, 10.1)), tidy=True)

dress("ossuary",
      p("r/rooms_rubble", 11.0, 13.7, 40, 1.2, find="rubble", trip=True, solid=False),
      # The work: a copper, its wood, the scoops and the bones laid out by kind.
      p("w/copper", 2.62, 3.58, 45, 0.95), p("s/scoops", 3.55, 3.1, 0, 0.9), p("w/wood_stack", 2.4, 4.7, 90, 1.2), p("w/ash_heap", 3.7, 4.2, 0, 0.7), p("w/puddle_b", 3.8, 5.2, 0, 1.0, 0.012), p("w/basket_b", 4.4, 3.6, 0, 1.3), p("r/rooms_skull", 4.4, 3.6, 40, 0.9, 0.14),
      p("w/loft_boards", 5.4, 5.5, 0, (1.0, 1, 1.6)), many("bone_a", [(4.7 + i * .2, 5.5, 90, 1.0, 0.03) for i in range(8)]), many("bone_b", [(6.8, 5.4, 20), (6.9, 5.7, 70)]),
      # Low walls of skulls round the great mound, and the monk who began it.
      p("skull_row", 10.0, 9.4), p("skull_row", 11.45, 8.0, 90), p("skull_row", 8.55, 8.0, -90), many("w/candle", [(9.45, 9.62, 0, 1.4), (10.5, 9.65, 0, 1.6)]), many("w/candle_stub", [(9.75, 9.7, 30, 1.6), (10.25, 9.75, 80, 1.4), (11.75, 7.6, 0, 1.5)]), p("wreath_flat", 10.0, 9.95, 10, 0.8, 0.012),
      p("w/strongbox", 17.3, 4.4, -20, 0.85, find="chest"), p("w/strongbox_open", 17.3, 4.4, -20, 0.85, find="chest", after=True), p("w/candle_rack", 4.9, 12.7, 90, 0.8, solid=False), p("w/broom", 4.12, 1.3, 90, 1.1),
      many("r/rooms_skull_pile", [(15.4, 12.5, 30, 1.1), (14.5, 13.0, 120), (5.5, 11.4, 200)]), p("bone_b", 15.0, 12.0, 0, 1.1, find="mound"), many("bone_a", [(14.6, 11.9, 20), (15.2, 11.7, 100), (14.9, 11.6, 60)], find="mound", after=True),
      scatter("ossuary", ["bone_a", "bone_b", "chips", "r/rooms_skull"], 16, ".,"), cracks("ossuary", 6), many("dust", [(12.4, 10.4, 40, 1, 0.012), (4.8, 8.2, 0, 1, 0.012)]),
      lamps=[(3.0, 4.2, 1.4, CANDLE, 1.8, 5.0), (10.0, 10.0, 1.1, CANDLE, 2.6, 5.5), (5.3, 12.6, 1.6, CANDLE, 1.8, 5.0), (16.8, 5.0, 1.8, PALE, 0.7, 4.5)],
      finds=dict(look=(10.0, 9.8), mound=(15.0, 12.2), chest=(17.2, 4.6), rubble=(11.0, 13.7)), tidy=True)

dress("flooded_crypt",
      p("r/rooms_rubble", 13.6, 13.6, 80, 1.2, find="rubble", trip=True, solid=False),
      # Where the water set them down.
      p("r/rooms_coffin_open", 8.5, 2.6, 82, 0.95, 0.12, find="coffin", tip=8), p("r/rooms_coffin_open", 8.5, 2.6, 82, 0.95, 0.0, find="coffin", after=True), p("lid_thrown", 6.9, 2.45, 20, 0.7, find="coffin", after=True),
      p("r/rooms_coffin_open", 12.4, 5.5, 33, 1.05, -0.1, tip=6), p("lid_thrown", 14.2, 6.6, 70, 0.9, -0.14), p("r/rooms_coffin_open", 3.4, 1.7, -14, 1.0, -0.1, tip=-7),
      p("wreath_flat", 10.6, 4.6, 20, 1.0, 0.03), p("r/flowers_red", 10.9, 4.9, 0, 0.6, 0.0), many("w/candle_stub", [(3.3, 5.2, 0, 1.6), (3.5, 5.5, 70, 1.4)]), p("wreath_flat", 3.3, 4.8, 80, 0.9, 0.012),
      many("urn_round", [(9.6, 6.1, 0, 1, -0.16), (18.4, 7.2, 40), (1.6, 3.6, 0)]), many("urn_tall", [(18.8, 7.5, 0), (1.4, 4.1, 50)]), p("urn_smashed", 19.6, 6.9, 30), many("r/rooms_skull", [(6.6, 3.4, 40), (14.6, 7.4, 200), (18.2, 5.0, 100)]), many("bone_b", [(10.4, 3.5, 30), (6.4, 7.6, 100), (17.9, 5.4, 20)]),
      # How high it stood, and what it left.
      many("tideline", [(x, 1.02, 0, (1.0, 1.2, 1), 1.15) for x in (2.2, 4.4, 6.6, 8.8, 11.0, 13.2, 15.4, 17.6, 19.8)] + [(x, 1.03, 0, (1.0, 1, 1), 0.92) for x in (3.2, 7.6, 12.1, 16.5)]), many("stain_b", [(5.6, 1.02, 0, 1, 1.7), (14.2, 1.02, 0, 1, 1.6)]),
      p("s/silt_heap", 18.9, 3.6, 10, 0.95, find="silt"), p("s/silt_heap", 18.9, 3.6, 10, (0.95, 0.45, 1.0), find="silt", after=True), p("s/drift_branch", 17.6, 3.7, 70), p("s/branch", 5.6, 5.0, 30, 0.9, -0.05), p("s/scrap_rag", 17.7, 4.4, 20, 1.5),
      moss("flooded_crypt", ".", "~w", 0.5), scatter("flooded_crypt", ["moss_patch_0", "moss_patch_1"], 9, ".", y=0.013), cracks("flooded_crypt", 4), scatter("flooded_crypt", ["chips"], 6),
      lamps=[(3.4, 5.4, 0.9, CANDLE, 1.6, 4.5), (11.0, 5.0, 2.2, (0.5, 0.85, 0.8), 1.4, 7.0), (18.5, 5.0, 1.8, PALE, 0.8, 5.0)],
      finds=dict(look=(4.4, 3.0), coffin=(7.7, 2.6), silt=(18.9, 3.8), rubble=(13.6, 13.6)), tidy=True)
