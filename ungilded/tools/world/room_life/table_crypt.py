"""Crypt rooms."""
from dress import dress, many, p
from marks import cracks, scatter

CANDLE = (1.0, 0.62, 0.28)
TABLE = 23.05

dress("burial_hall",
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
      finds=dict(look=(5.5, 6.6), niche=(1.5, 4.5), coffin=(11.5, 9.5), urns=(17.0, 0.8, dict(back=True))), own=[(6, 5), (11, 9), (16, 5), (17, 5), (16, 9), (17, 9), (5, 3)] + [(x, z) for x in (4, 6, 9, 15, 18, 20) for z in (1, 13)], tidy=True)
