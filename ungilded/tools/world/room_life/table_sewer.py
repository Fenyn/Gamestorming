"""Sewer rooms."""
from dress import dress, many, p
from marks import cracks, kerbs, moss, scatter

WARM, PALE = (1.0, 0.66, 0.32), (0.75, 0.9, 1.0)

dress("cistern",
      p("sluice", 13.0, 0.36, back=True), p("rust_run", 12.6, 0.6, size=0.6, back=True),
      # The wages behind the grating, wound by the same chain.
      p("strong_niche", 15.95, 0.02, back=True), p("w/strongbox", 15.95, 0.34, size=1.0, y=0.1, back=True, find="wheel"), p("w/strongbox_open", 15.95, 0.36, size=1.0, y=0.1, back=True, find="wheel", after=True),
      p("niche_bars", 15.95, 0.02, back=True, find="wheel"), p("niche_bars_up", 15.95, 0.02, back=True, find="wheel", after=True),
      p("gauge_post", 4.5, 0.5, size=0.9, back=True),
      # The front of the room, low so that the view stays open.
      p("w/iron_bars", 13.0, 0.5, front=True), p("s/brick_stack", 14.7, 0.5, 15, front=True), p("w/crate_a", 15.6, 0.5, 8, front=True), p("w/crate_a", 16.4, 0.45, -6, front=True), p("w/barrel", 4.5, 0.5, front=True),
      # The keepers' corner.
      p("w/straw_bed_b", 2.62, 11.75, 90), p("bedroll", 2.6, 11.25, 8, y=0.17, find="bedding"), p("w/blanket_thrown", 3.0, 11.2, 40, find="bedding", after=True),
      p("w/crate_b", 3.45, 12.55, 12), p("w/mug_a", 3.4, 12.5, 0, 1.4, 0.3), p("w/paper_rolls", 3.55, 12.6, 40, 0.9, 0.3), p("w/loft_stool", 3.95, 11.75, 20, 1.1), p("toolbox", 4.6, 12.6, -10), p("w/boots", 3.2, 11.0, 30, 1.1),
      p("w/hand_lantern", 3.25, 12.75, 0, 1.2, 0.3), p("w/bucket", 5.35, 12.75, 0, 0.9), p("w/basket_a", 4.2, 12.8, 0, 0.9),
      # The landing.
      p("c/rooms_rooms_crate", 18.5, 3.5, 6), p("c/rooms_rooms_crate", 19.4, 3.5, -4, 0.9), p("w/crate_b", 18.55, 3.45, 22, 1.0, 0.7), p("c/rooms_rooms_crate_turned", 17.5, 2.5, 10, 0.9), p("c/rooms_rooms_barrel", 19.45, 4.45, 30, 0.85),
      p("w/rope_coil", 17.4, 3.6, 30, 1.1), p("w/bottles_a", 18.2, 4.3),
      p("s/rat_hole", 2.02, 3.9, 90, 1.25), p("s/rag_crumbs", 2.5, 3.9, 90, y=0.012), p("bone_b", 2.75, 4.35, 40, 0.9),
      kerbs("cistern"), moss("cistern", share=0.45), moss("cistern", ".", "#", 0.35),
      many("s/weed", [(x, z, x * 50, 0.9, -0.18) for x, z in ((5.15, 9.7), (5.12, 11.3), (7.6, 12.85), (11.2, 12.85), (6.8, 3.15), (10.7, 3.15), (15.85, 10.2), (5.12, 5.8))]),
      many("s/foam", [(5.9, 4.7, 30, 0.8, 0.02), (14.9, 12.0, 100, 0.9, 0.02), (6.2, 11.9, 200, 0.7, 0.02)], paint="sewer/film_afloat"), p("s/drift_branch", 12.4, 11.7, 30, 0.8),
      many("gap", [(17.5, 11.5, 0, 1, 0.011), (11.5, 14.45, 90, 1, 0.011)]), many("chips", [(17.2, 12.2, 0, 0.9), (11.9, 13.9, 90, 0.8)]), cracks("cistern", 7, ".="),
      many("tideline", [(2.02, 3.9, 90, 0.9, 0.42), (2.02, 11.9, 90, 0.9, 0.42)]), many("tideline", [(9.0, 0.02, 0, 0.9, 0.42), (18.9, 0.02, 0, 0.9, 0.42), (6.0, 0.02, 0, 0.9, 0.42)], back=True),
      lamps=[(14.0, 1.7, 1.9, WARM, 2.6, 6.5, dict(back=True)), (4.9, 1.6, 1.8, PALE, 1.4, 4.5, dict(back=True)), (3.4, 11.9, 1.1, WARM, 2.2, 5.0), (18.4, 4.6, 1.8, WARM, 1.4, 5.0)],
      finds=dict(look=(4.5, 0.5, dict(back=True)), wheel=(14.3, 0.5, dict(back=True)), bedding=(2.6, 11.4), hole=(2.4, 3.9)), tidy=True)

AFLOAT = "sewer/film_afloat"

dress("dump",
      # Where the rakers sorted: a table, and a basket each for metal, bone and rag.
      p("w/home_table", 7.5, 2.5, 90), p("s/sieve", 7.35, 2.5, 20, 1.0, 0.46), p("w/horseshoe", 7.8, 2.45, 40, 1.2, 0.46), p("bone_b", 7.7, 2.7, 10, 0.7, 0.46),
      p("w/basket_a", 6.35, 1.45, 0, 1.25), many("w/horseshoe", [(6.33, 1.42, 20, 1.2, 0.3), (6.4, 1.5, 100, 1.1, 0.32)]), p("w/basket_a", 6.4, 2.1, 30, 1.25), many("bone_a", [(6.38, 2.1, 20, 0.8, 0.32), (6.45, 2.12, 100, 0.8, 0.34)]),
      p("w/basket_b", 6.4, 2.75, 10, 1.3), p("s/rubbish_wad", 6.4, 2.75, 10, 0.6, 0.26), p("w/loft_stool", 8.4, 2.75, 30, 1.1), p("w/hand_lantern", 7.2, 2.7, 0, 1.0, 0.46),
      # The load nobody tipped, on the way from the gate.
      p("s/old_barrow", 4.3, 5.5, 12), p("s/shovel", 3.55, 4.9, 30), p("w/mud_track", 3.7, 6.7, 90, 0.8, 0.012), p("w/rubbish_sack_b", 3.5, 5.4, 60, 0.9),
      # Rags, sold by weight.
      p("w/rag_heap", 9.4, 13.5, 0, 1.25, find="rags"), p("w/rag_heap", 9.4, 13.6, 20, (1.2, 0.5, 1.1), find="rags", after=True), p("w/rubbish_sack_a", 9.95, 13.3, 20), p("s/scrap_rag", 8.6, 13.1, 30, 1.4), p("s/scrap_rag", 8.9, 12.6, 100, 1.2),
      # The rats' corner.
      p("s/nest", 3.6, 12.6, 20, 0.9), p("s/rat_hole", 2.02, 12.6, 90, 1.3), p("s/rag_crumbs", 2.6, 12.4, 90, y=0.012), many("s/scrap_straw", [(4.8, 12.2, 20, 1.4), (4.6, 13.0, 80, 1.3)]), p("bone_a", 4.2, 12.3, 40, 0.8, 0.08), p("w/rubbish_sack_c", 3.5, 11.45, 10),
      # The raker's box behind the last heaps, and what fills the other corners.
      p("w/strongbox", 14.5, 3.5, 20, 1.15, find="box"), p("w/strongbox_open", 14.5, 3.5, 20, 1.15, find="box", after=True), p("w/loft_boards", 14.4, 4.2, 8, 0.7),
      p("w/junk_pile_a", 11.5, 7.5, 20, 0.7), p("w/refuse_heap", 16.5, 8.5, 60), p("w/crate_c", 16.5, 12.5, 10), p("w/cart_wheel", 16.45, 12.55, 20, 1.0, 0.36, tip=78), p("w/iron_scrap", 16.4, 7.9, 200, 0.55, solid=False),
      moss("dump", ".", "#", 0.3), many("s/scrap_rag", [(8.8, 6.3, 0, 1.3), (12.6, 9.0, 70, 1.4), (6.7, 10.9, 120, 1.3)]), many("s/scrap_bark", [(11.2, 11.9, 0, 1.5), (13.3, 5.6, 60, 1.5)]), cracks("dump", 6),
      many("tideline", [(2.02, 12.0, 90, 0.8, 0.42)]), p("gap", 13.5, 7.5, 0, 1, 0.011),
      lamps=[(7.3, 2.9, 1.3, WARM, 2.4, 5.5), (14.4, 4.0, 1.3, WARM, 1.0, 4.0), (9.2, 12.6, 1.4, PALE, 1.0, 4.0)],
      finds=dict(look=(6.4, 2.1), rags=(9.4, 13.4), box=(14.5, 3.5), nest=(3.4, 12.6)), own=[(7, 2), (4, 5), (9, 13), (3, 11), (14, 3), (11, 7), (16, 8), (16, 12)], tidy=True)

dress("junction",
      # Where each crew's take was counted.
      p("s/tally", 2.4, 0.01, size=1.15, y=-0.35, back=True), p("w/rakes", 3.7, 0.06, back=True), p("w/bucket", 4.4, 0.4, 20, back=True), p("w/loft_stool", 1.6, 0.6, 30, 1.1, back=True), p("w/rubbish_sack_a", 1.4, 0.35, 0, 0.8, back=True, solid=False),
      p("w/crate_c", 6.5, 9.5, 90), p("w/strongbox", 6.5, 9.5, 80, 0.9, 0.36, find="box"), p("w/strongbox_open", 6.5, 9.5, 80, 0.9, 0.36, find="box", after=True), p("w/loft_stool", 5.6, 9.9, 0, 1.1), p("w/loft_stool", 5.7, 8.9, 50, 1.1), p("w/hand_lantern", 5.2, 9.4, 0, 1.2),
      p("w/barrel_a", 6.5, 12.5), p("w/mug_a", 6.4, 12.45, 0, 1.4, 0.84), p("w/mug_b", 6.65, 12.6, 90, 1.4, 0.84),
      p("w/refuse_heap", 15.5, 9.5, 40, 0.95), p("w/rag_heap", 15.5, 12.5, 10, 1.15), p("w/rubbish_sack_b", 15.6, 12.7, 60, 0.9), p("w/basket_b", 16.4, 12.9, 0, 1.2),
      # A wall that somebody opened and closed again.
      p("s/loose_bricks", 18.6, 0.05, 0, 1.1, back=True, find="bricks"), p("s/rat_hole", 18.6, 0.01, 0, 1.3, y=0.3, back=True, find="bricks", after=True), p("s/loose_bricks", 18.7, 0.3, 20, 1.1, back=True, find="bricks", after=True),
      # What the drains bring and what they leave.
      many("s/rubbish_wad", [(2.75, 10.4, 80, 1.1, -0.03), (2.8, 11.5, 100, 1.0, -0.03), (18.25, 10.8, 90, 1.1, -0.03), (10.4, 2.8, 0, 1.0, -0.03), (11.5, 19.2, 10, 1.1, -0.03)]), many("s/scrap_rag", [(5.1, 11.4, 60, 1.6, 0.02), (16.0, 10.3, 20, 1.6, 0.02)]),
      p("s/drift_branch", 13.3, 8.4, 30, 0.9), many("s/foam", [(11.1, 5.6, 0, 0.8, 0.02), (11.0, 15.9, 90, 0.8, 0.02), (6.2, 10.9, 40, 0.7, 0.02)], paint=AFLOAT),
      many("tideline", [(2.5, 0.02, 0, 1.4, 0.42), (18.6, 0.02, 0, 1.4, 0.42), (6.1, 0.02, 0, 0.9, 0.42), (15.9, 0.02, 0, 0.9, 0.42)], back=True), p("s/grease", 19.8, 0.01, 0, 0.9, -0.3, back=True), p("s/grease", 6.2, 0.01, 0, 0.9, -0.3, back=True),
      kerbs("junction"), moss("junction", share=0.4), moss("junction", ".", "#", 0.25), cracks("junction", 8),
      many("s/weed", [(9.95, 5.4, 90, 0.9, -0.12), (12.05, 16.4, 270, 0.9, -0.12), (8.05, 9.4, 90, 0.9, -0.12), (13.95, 12.6, 270, 0.9, -0.12), (5.6, 11.95, 0, 0.9, -0.12), (17.7, 9.95, 0, 0.9, -0.12)]),
      lamps=[(3.0, 0.9, 1.8, WARM, 2.0, 5.5, dict(back=True)), (5.6, 9.4, 1.2, WARM, 1.8, 4.5), (18.4, 1.0, 1.6, PALE, 1.1, 4.5, dict(back=True))],
      finds=dict(look=(2.4, 0.3, dict(back=True)), bricks=(18.6, 0.3, dict(back=True)), box=(6.5, 9.5)), own=[(6, 9), (6, 12), (15, 9), (15, 12)], tidy=True)

dress("smugglers_den",
      # The game the watch broke up.
      p("t/tavern_table", 7.0, 6.45), p("w/game_board", 7.0, 6.45, 8, 1.3, 0.67), p("t/tankard", 6.5, 6.35, 0, 1.2, 0.67), p("t/tankard", 7.5, 6.6, 90, 1.2, 0.67), p("t/dagger", 6.6, 6.65, 30, 1.2, 0.68), p("w/candle_stub", 7.3, 6.25, 0, 1.4, 0.67),
      p("t/tavern_stool", 5.7, 6.5, 20, 1.1), p("t/tavern_stool", 8.4, 6.8, 70, 1.1, 0.16, tip=90), p("t/tavern_stool", 6.7, 7.4, 0, 1.1, 0.16, tip=80), p("w/barrel_a", 7.5, 5.4, 0, 0.9), p("w/bottles_a", 7.5, 5.4, 0, 1.1, 0.77),
      # The wine they could not carry.
      p("c/rooms_rooms_barrel_stack", 7.0, 10.55), many("w/barrel_a", [(6.5, 11.55, 20, 1.0), (7.45, 11.5, 60, 1.0)]), p("s/cask_half", 5.4, 11.3, 40, 1.2), p("w/bottles_b", 8.4, 11.6, 0, 1.2), p("t/tankard", 5.7, 10.7, 0, 1.2), p("w/rope_coil", 8.5, 10.4, 30, 1.2),
      # Who owed what.
      p("w/notes_table", 4.5, 3.5), p("w/paper_rolls", 4.45, 3.45, 20, 1.1, 0.53, find="ledger"), p("w/loft_stool", 4.6, 4.35, 0, 1.1), many("w/crate_c", [(3.5, 3.5, 90, 0.95), (3.5, 4.5, 80, 0.9)]), p("w/bottles_a", 3.5, 3.45, 0, 1.1, 0.36), p("w/candle", 4.85, 3.35, 0, 1.4, 0.53),
      p("s/loose_bricks", 1.02, 4.45, 90, 1.1, find="bricks"), p("s/rat_hole", 1.01, 4.45, 90, 1.3, 0.3, find="bricks", after=True), p("s/loose_bricks", 1.3, 4.5, 110, 1.1, find="bricks", after=True),
      p("w/crate_b", 8.5, 2.5, 20, 1.3), p("w/hand_lantern", 8.5, 2.5, 0, 1.0, 0.42),
      # Six beds, left in a hurry.
      many("w/straw_bed_b", [(6.2, 14.15, 90), (7.4, 14.2, 88), (8.6, 14.1, 93), (9.8, 14.15, 90), (7.0, 12.75, 4), (9.0, 12.7, -5)]), many("w/blanket_thrown", [(6.2, 13.8, 90, 0.9, 0.2), (8.7, 13.5, 50), (9.3, 12.9, 10, 0.9, 0.2)]), p("w/blanket_folded", 7.4, 14.6, 0, 1.0, 0.2),
      p("w/boots", 8.0, 13.35, 20, 1.1), p("w/crate_b", 5.5, 13.5, 0, 1.3), p("w/candle", 5.5, 13.5, 0, 1.4, 0.42), p("w/game_board", 5.35, 13.6, 30, 0.8, 0.42),
      # The strongbox, still under its blanket.
      p("w/strongbox", 14.5, 2.5, 0, 1.15, find="strongbox"), p("w/strongbox_open", 14.5, 2.5, 0, 1.15, find="strongbox", after=True), p("w/blanket_thrown", 14.6, 3.3, 20, find="strongbox", after=True), p("w/blanket_thrown", 14.5, 2.5, 10, 1.05, 0.5, find="strongbox"),
      p("w/crate_c", 14.5, 5.5, 90), p("w/bottles_b", 14.5, 5.4, 0, 1.2, 0.36), many("w/bottles_a", [(17.4, 12.4, 0, 1.1), (21.2, 12.5, 40, 1.1), (20.4, 4.4, 0, 1.1)]), many("s/scrap_straw", [(18.5, 12.6, 0, 1.6), (20.0, 12.3, 60, 1.6), (6.0, 9.6, 30, 1.6), (21.3, 9.6, 80, 1.6)]),
      moss("smugglers_den", ".", "#", 0.2), cracks("smugglers_den", 8), scatter("smugglers_den", ["chips"], 5),
      lamps=[(7.0, 6.9, 1.6, WARM, 2.8, 6.0), (4.6, 4.0, 1.4, WARM, 1.6, 4.0), (5.8, 13.1, 1.3, WARM, 1.2, 4.0), (14.6, 3.6, 1.4, WARM, 1.2, 4.5)],
      finds=dict(look=(7.0, 6.6), strongbox=(14.5, 2.6), bricks=(1.4, 4.5), ledger=(4.5, 3.6)), own=[(6, 6), (7, 6), (7, 5), (6, 11), (7, 11), (6, 10), (7, 10), (3, 3), (4, 3), (3, 4), (8, 2), (5, 13), (14, 2), (14, 5)], tidy=True)

dress("long_drain",
      # The lime, and where he threw it last.
      p("s/lime_tub", 15.5, 2.45, 10, 1.5), many("w/sack_a", [(14.6, 1.35, 20, 0.9), (15.1, 1.25, 80, 0.85)]), many("s/lime_wall", [(13.7, 0.01, 0, 1.1), (15.9, 0.01, 0, 1.3), (17.0, 0.01, 0, 1.0)], back=True), p("s/shovel", 16.3, 2.3, 20),
      many("s/lime_floor", [(14.9, 3.3, 20, 1.6), (16.2, 3.0, 80, 1.5), (12.6, 4.4, 0, 1.7), (18.6, 4.5, 10, 1.6), (10.7, 4.3, 90, 1.4), (5.2, 4.4, 0, 1.6), (12.0, 7.4, 0, 1.6), (17.2, 7.5, 20, 1.5), (25.0, 7.4, 0, 1.6)]),
      p("toolbox", 18.3, 1.5, 0, 1.15, find="tools"), p("w/tool_roll", 18.2, 1.9, 20, 1.2, find="tools", after=True),
      # He dams one side to clean the other.
      p("s/stop_boards", 14.05, 6.0, 90, (1.75, 0.8, 1), y=-0.25, mt=90, find="boards"), p("s/stop_boards", 14.2, 7.3, 0, 0.8, find="boards", after=True), many("w/loft_boards", [(15.7, 7.45, 4, 0.9), (15.8, 7.7, -3, 0.9, 0.02)]),
      # His own corner: a crate, a lantern and a meal.
      p("w/crate_c", 23.5, 9.5, 8), p("w/hand_lantern", 23.25, 9.45, 0, 1.0, 0.36), p("w/meal", 23.7, 9.5, 0, 1.1, 0.36), p("w/loft_stool", 22.6, 9.6, 0, 1.1), p("w/barrel_a", 7.5, 9.5, 0, 0.95), p("w/bucket", 8.3, 9.4, 40), p("s/shovel", 7.0, 9.1, 200),
      many("s/rubbish_wad", [(7.75, 5.4, 80, 1.0, -0.03), (20.8, 6.5, 100, 1.1, -0.03), (20.8, 5.3, 70, 0.9, -0.03)]), many("s/scrap_rag", [(8.05, 5.6, 0, 1.4, 0.05), (21.1, 6.1, 60, 1.4, 0.05)]), p("s/drift_branch", 19.7, 5.8, 70, 0.9),
      kerbs("long_drain"), moss("long_drain", share=0.2), cracks("long_drain", 7), many("tideline", [(3.0, 0.02, 0, 1.4, 0.42), (9.0, 0.02, 0, 1.4, 0.42), (21.0, 0.02, 0, 1.4, 0.42)], back=True), p("s/worn_path", 1.0, 4.0, 0, (1.2, 1, 1), 0.008, paint="sewer/film"),
      lamps=[(15.4, 2.9, 1.6, WARM, 2.0, 5.5), (23.0, 9.1, 1.2, WARM, 1.5, 4.0)],
      finds=dict(look=(15.5, 2.5), tools=(18.3, 1.6), boards=(14.1, 6.4)), own=[(15, 2), (23, 9), (7, 9)], tidy=True)

dress("spillway",
      p("s/depth_post", 7.3, 10.5, 90, (1.6, 1.3, 1.6), 0.15), p("s/silt_bar", 7.2, 8.0, 0, 0.95, 0.0),
      # What the fall carried down.
      p("s/silt_heap", 16.7, 9.0, 80, 1.1, find="silt"), p("s/silt_heap", 16.7, 9.0, 80, (1.1, 0.6, 1.1), find="silt", after=True), p("dug", 16.7, 9.0, 80, 0.5, 0.17, find="silt", after=True), p("s/branch", 17.0, 10.0, 60), p("s/drift_branch", 15.6, 9.7, 80), p("s/rubbish_wad", 16.4, 8.0, 20), p("bone_b", 17.3, 8.5, 20, 0.8),
      many("s/drift_branch", [(6.4, 13.2, 80, 0.9), (13.6, 15.4, 10, 0.9)]), many("s/scrap_rag", [(5.4, 12.0, 20, 1.5), (14.6, 15.8, 70, 1.4)]),
      p("s/pier_chunk", 2.0, 16.5, 10, 1.05), p("c/rooms_rooms_barrel_broken", 3.5, 15.5, 40), p("s/drift_branch", 2.9, 14.6, 50), p("s/silt_heap", 4.4, 16.2, 0, 0.8), p("c/rooms_rooms_barrel_broken", 20.5, 16.5, 100, 0.95),
      # The inspector's way in, and what stands beside it.
      p("w/coal_hatch", 16.5, 0.45, back=True, size=0.95, find="hatch"), p("w/coal_hatch", 16.5, 0.45, back=True, size=0.95, find="hatch", after=True), p("w/crate_c", 19.5, 1.5, 0), p("w/paper_rolls", 19.4, 1.5, 20, 1.1, 0.36), p("w/hand_lantern", 19.75, 1.45, 0, 1.0, 0.36), p("w/barrel_a", 20.5, 1.5), p("w/loft_stool", 19.3, 2.4, 0, 1.1),
      p("w/crate_c", 1.5, 9.5, 90), p("w/rope_coil", 1.5, 9.5, 30, 1.2, 0.36), p("w/barrel_a", 20.5, 5.4),
      kerbs("spillway"), moss("spillway", share=0.4), moss("spillway", ".", "#", 0.2), cracks("spillway", 6), many("s/foam", [(8.7, 8.6, 0, 1.0, 0.02), (12.6, 8.5, 60, 1.0, 0.02), (11.0, 9.4, 120, 0.8, 0.02)], paint=AFLOAT),
      many("tideline", [(1.02, 12.0, 90, 1.3, 0.5), (1.02, 14.5, 90, 1.2, 0.5)]),
      lamps=[(19.2, 2.3, 1.3, WARM, 2.0, 5.5), (16.6, 9.2, 1.4, PALE, 0.9, 4.0)],
      finds=dict(look=(6.6, 10.5), hatch=(16.5, 1.5), silt=(16.5, 9.0)), own=[(1, 16), (2, 16), (3, 15), (20, 16), (19, 1), (20, 1), (1, 9), (20, 5)], tidy=True)

BEDS = "filter_beds"
dress(BEDS,
      kerbs(BEDS, ".", ",R", 0.08), kerbs(BEDS),
      scatter(BEDS, ["r/pebble", "r/rock", "chips"], 60, ",", 1, (0.7, 1.1)), scatter(BEDS, ["c/rooms_sewer_stones"], 14, ",", 2, (0.6, 0.9)),
      # What they took out of the beds, and the planks they stood on.
      many("s/silt_heap", [(5.5, 14.5, 10, 0.9), (4.9, 7.4, 60, 1.1), (15.5, 7.5, 20, 0.85), (4.5, 6.6, 0, 0.7), (13.0, 5.5, 100, 1.1), (7.0, 4.5, 0, 1.0)]),
      many("w/plank_walk", [(4.0, 4.4, 0), (13.4, 7.1, 90, 0.9), (6.5, 12.4, 0, 1.0)]), p("s/shovel", 5.9, 7.2, 40), p("s/old_barrow", 9.9, 5.7, 78, solid=False), p("w/bucket", 7.7, 5.2, 0),
      # The crew's wall.
      p("w/tool_rack", 5.5, 0.03, back=True, size=1.1, y=0.05), p("s/scoops", 7.1, 0.05, back=True), p("w/bucket", 6.5, 0.4, 30, back=True),
      p("w/barrel_a", 9.5, 1.5), p("s/sieve", 9.5, 1.5, 10, 1.2, 0.87, find="sieve"), p("s/sieve", 10.3, 1.4, 10, 1.2, find="sieve", after=True), p("s/silt_heap", 10.6, 1.7, 10, 0.45),
      p("w/pipe_thick_straight", 12.6, 0.12, y=0.95, back=True), p("w/pipe_thick_elbow", 14.6, 0.12, y=1.12, back=True, find="pipe"), p("w/pipe_thick_elbow", 14.9, 0.5, 70, y=0.05, back=True, find="pipe", after=True, tip=90), p("s/silt_heap", 14.7, 0.6, 0, 0.5, back=True),
      many("w/crate_c", [(1.5, 1.5, 90), (2.5, 1.45, 4)]), p("w/tool_roll", 2.5, 1.45, 20, 1.2, 0.36), p("w/barrel_a", 18.5, 1.5), p("s/brick_stack", 1.5, 18.5, 0, 1.2), p("c/rooms_rooms_crate", 18.5, 18.5, 5, 0.9),
      moss(BEDS, share=0.4), cracks(BEDS, 6), many("s/weed", [(11.05, 13.2, 90, 0.9, -0.12), (13.4, 11.05, 0, 0.9, -0.12), (16.95, 14.6, 270, 0.9, -0.12)]), p("s/foam", 15.4, 15.3, 0, 0.7, 0.02, paint=AFLOAT),
      lamps=[(6.4, 2.0, 1.7, WARM, 2.2, 5.5), (14.4, 2.0, 1.6, WARM, 1.3, 4.5)],
      finds=dict(look=(5.5, 0.4, dict(back=True)), sieve=(9.5, 1.6), pipe=(14.7, 0.4, dict(back=True))),
      own=[(5, 14), (4, 7), (5, 7), (15, 7), (4, 6), (12, 5), (13, 5), (6, 4), (7, 4), (1, 1), (2, 1), (9, 1), (18, 1), (1, 18), (18, 18)], tidy=True)
