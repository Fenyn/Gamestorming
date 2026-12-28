"""The lower ward as plain blocks: the picture assets/world/screens/w1_ward.txt and scenes/world/landmarks/w1_ward.tscn.
Every house stands at its true size, in floors that HouseCutaway switches off. The models replace the blocks one by one.
Afterwards run: tools/world/screens.ps1 paint w1_ward
With "draft <folder>" both files go to that folder and the game keeps its own."""
import json, math, os, random, re, sys
import hooks

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "world"))
import footprint
W, H, FLOOR, FOOT = 47, 40, 2.5, 0.45

# name, x, z, width, depth, floors, ridge height, look
HOUSES = [
    ("A", 11, 9, 10, 12, 4, 16, "tavern"), ("B", 11, 2, 6, 7, 4, 14.5, "plaster"), ("C", 17, 2, 4, 7, 5, 15.5, "blue"), ("J", 4, 0, 7, 8, 1, 5, "boards"),
    ("K", 3, 8, 5, 7, 5, 16, "timber"), ("G", 3, 15, 5, 8, 4, 13.5, "boards"), ("D", 26, 16, 6, 5, 5, 16, "stone"), ("E", 26, 7, 6, 7, 6, 20, "brick"),
    ("L", 28, 14, 4, 2, 4, 13, "timber"), ("M", 32, 6, 5, 8, 5, 16, "timber"), ("N", 39, 5, 8, 9, 5, 18.5, "plaster"), ("F", 40, 14, 7, 7, 3, 12.5, "stone"),
    ("O", 25, 0, 7, 7, 6, 20, "timber"), ("P", 29, 24, 4, 6, 4, 13, "brick"), ("Q", 35, 24, 6, 6, 4, 14.5, "timber"), ("R", 41, 24, 6, 6, 5, 17, "stone"),
    ("S", 25, 29, 4, 3, 3, 10.5, "boards"), ("T", 13, 24, 7, 4, 4, 13, "timber"), ("U", 18, 29, 5, 6, 5, 16, "plaster"), ("V", 10, 24, 3, 4, 3, 10.5, "boards"),
    ("X", 7, 28, 11, 8, 4, 16, "brick"), ("Y", 3, 28, 2, 8, 4, 13, "timber"), ("Z", 23, 34, 9, 6, 4, 14.5, "timber"), ("W", 32, 0, 15, 5, 5, 16, "brick"),
    # Fillers between them.
    ("a", 39, 33, 9, 6, 4, 14.5, "timber"), ("c", 32, 5, 5, 1, 4, 12, "stone"),
    ("g", 7.7, -6.4, 4, 6, 4, 13, "brick"),
    ("i", 13, 36.2, 6, 7, 4, 14.5, "plaster"), ("j", 3, 36.2, 6, 7, 6, 20, "brick"), ("l", 9, 36.2, 4, 6, 4, 13, "brick"), ("m", 19, 36.2, 4, 6, 4, 13, "brick"),
]
STANDINS = {"a": "Z", "g": "P", "i": "B", "j": "E", "l": "P", "m": "P"}  # fillers that borrow another house's model. None borrows a house with a trade on its front
# Both sides of the king's road above the stair: the house whose model stands there, x, the height of its foot, z. Nobody walks there.
ROAD = [("west_C", 15.7, 1.4, -5.6), ("west_E", 12.4, 2.6, -12.8), ("west_S", 14.2, 3.8, -16.0), ("west_D", 12.8, 3.8, -21.1),
        ("east_O", 26.2, 1.4, -7.2), ("east_B", 27.0, 2.6, -14.4), ("east_F", 26.8, 3.8, -21.4)]
# The street that runs on south behind the bank of the sewer steps, x 32 to 36: the same for its houses. Nobody walks there.
SOUTH = [("south1_N", 24, 0.42, 40.2), ("south2_O", 25, 0.95, 49.6), ("south3_Q", 36, 0.42, 40.1), ("south4_U", 42.3, 0.42, 40.1), ("south5_N", 36, 0.95, 46.6), ("south6_E", 31, 1.2, 53)]
TURNED = ("a", "g", "south1_N", "south2_O", "south6_E")  # turned half round, for the detailed front to face the player
NEAR = ("west_C", "east_O")  # in the ward's fog. The others wear the road's thinner haze, or they would be paler than the gate behind them: stone/far_houses.gd
GATE = (22.75, 3.9, -20.5)
# Levels of 0.25 m on the stair's rows 0 to 6: a landing 2 m deep, then the slope. low_stair.gd has its steps on it.
CLIMB = (6, 6, 6, 5, 3, 1, 0)
LANDING = 1.5
ACROSS = {"E"}  # the ridge runs east-west whatever the longer side
ROOMS = {"room_floor": (0.55, 0.52, 0.48), "room_wall": (0.7, 0.67, 0.62), "room_cap": (0.55, 0.52, 0.48),
         # In their own colour: the inner walls' plaster, bedding, and wood lighter than the floor.
         "room_plaster": (0.17, 0.16, 0.135), "room_wood": (0.185, 0.13, 0.08),
         "bed_brown": (0.15, 0.108, 0.078), "bed_red": (0.158, 0.09, 0.075), "bed_ochre": (0.155, 0.122, 0.072), "bed_sack": (0.18, 0.162, 0.13)}
GRAIN = {"room_plaster": 0.5, "room_wood": 0.85}  # how much of the planks' streaks shows on them  # source colours for cut_room.gdshader
LOOKS = {"plaster": (0.21, 0.185, 0.15), "blue": (0.085, 0.105, 0.14), "boards": (0.17, 0.125, 0.09), "timber": (0.125, 0.085, 0.06),
         "stone": (0.115, 0.135, 0.13), "brick": (0.18, 0.105, 0.085), "wall": (0.21, 0.22, 0.235), "wood": (0.24, 0.17, 0.11), "roof": (0.075, 0.085, 0.105), "rim": (0.34, 0.31, 0.26), "edge": (0.13, 0.095, 0.07),
         "foot": (0.12, 0.125, 0.12), "pane": (0.07, 0.09, 0.105), "far": (0.16, 0.17, 0.17)}
SEEN = [(21, 0, 5, 21, "Street"), (20, 21, 9, 8, "Square"), (14, 21, 6, 3, "LaneWest"), (8, 21, 6, 3, "LaneWestEnd"), (8, 14, 3, 7, "AlleySouth"), (8, 8, 3, 6, "AlleyNorth"),
        (3, 23, 7, 5, "WallFoot"), (29, 21, 4, 3, "LaneEast"), (33, 20, 6, 4, "LaneEastEnd"), (32, 14, 8, 6, "Court"), (33, 24, 2, 6, "SewerLane"), (23, 29, 2, 5, "BackLane"),
        (25, 32, 7, 2, "BackLaneEnd"), (32, 30.25, 7.05, 2.75, "Yard"),
        # The yard is kept clear in two boxes that leave out the ground under the upper floors of the houses on both sides of the bank, or those would be cut to the foot whenever the camera looks south.
        (32.65, 33.1, 3.6, 0.75, "YardSouth"), (34.95, 34.3, 1, 1.75, "YardStep")]
# Zones that count while the party is anywhere in this box, and not only in their own.
REACH = {"Yard": (32, 30, 7, 6), "YardSouth": (32, 30, 7, 6)}
MARKS = {"TavernDoor": (21.5, 11.5), "ForgeDoor": (9.5, 8.5), "SickBench": (36.6, 17.35), "BoysTalk": (34.5, 22.5), "PalaceView": (23.5, 20.5), "Warden": (23.5, 7.5), "SewerSteps": (34.5, 33.5),
         "Pump": (24.6, 26.5), "Stall": (26.8, 26.45), "OneRoomHome": (5.5, 23.5), "OuterWall": (5.6, 26.3), "OldStonework": (30.5, 21.5)}


WARD = os.path.join(ROOT, "assets", "models", "scenery", "ward")
# Lamp posts: x, z, and the way the arm points in quarter turns from east (1 is south).
POSTS = [(21.42, 20.6, 0)]
# Wall lanterns: x, z on the wall, and the way they face in quarter turns from south (3 is east).
WALL_LAMPS = [(8, 18.4, 3), (15.5, 21, 0), (5.2, 23, 0), (33, 27.5, 3), (23, 30.6, 3), (35, 14, 0), (39.6, 14, 0), (32, 17.4, 3), (26, 17.8, 1), (29, 25.4, 1), (5, 32.5, 3)]
# Finished pieces that stand on the ground: name, x, z, quarter turns (4 is an eighth, level across the default view, and 5 has its front to the right of that view), and the size if it is not 1.
PIECES = [
    # The palace's old road, the gutter, the pump.
    ("old_road", 0, 0, 0), ("gutter_run", 0, 0, 0), ("pump_bare", 25, 25, 0),  # "pump" has a handle of its own. The girl's pictures hold this one's
   
    # Market against house P: food, pots, a barrow.
    ("trestle_a", 28.05, 25.05, 1), ("trestle_b", 28.05, 27.5, 1), ("barrow", 26.3, 28.35, 0), ("basket_a", 28.6, 26.28, 0), ("sack_a", 28.05, 28.8, 1),
    # Washhouse T: the trough before the copper's arch, the low rope south of the door, its coal hatch on the lane. The square before the door, z 26.2 to 27.4, stays clear, and nobody stands within 0.8 m of 21.5, 28.1, where the Friend comes out.
    ("wash_trough", 20.55, 24.72, 1, 0.85), ("bucket", 20.45, 23.2, 0), ("basket_b", 21.3, 28.75, 0), ("hang_rope", 20.7, 28.35, 4), ("coal_hatch", 15.6, 23.57, 2), ("coal_sack_a", 16.8, 23.7, 1),
    # Bakehouse U: oven wood in the nook, flour at the door.
    ("wood_stack", 18.5, 28.45, 0), ("wood_stack", 19.4, 28.4, 0), ("sack_b", 25.5, 28.75, 0),
    # Rag and bottle shop S.
    ("post_bottle", 28.75, 28.6, 0), ("rag_heap", 27.4, 28.75, 1), ("bottles_a", 27.0, 28.8, 0),
    # Guild store D: the cart stands along the wall under the hoist, clear of the goods door at x 26.6 to 28.3. Its porter is at the handles.
    ("handcart", 30.15, 21.58, 0), ("barrel_a", 26.25, 21.62, 0), ("sack_a", 26.3, 22.1, 0), ("coal_sack_b", 31.75, 21.54, 1),
    # Sacks set down at the foot of the stair, for the high town.
    ("sack_a", 24.75, 8.2, 0), ("sack_a", 25.2, 8.4, 1), ("sack_b", 25.0, 8.05, 0),
    # The tavern's barrels and coal.
    ("barrel_a", 21.45, 18.1, 0), ("barrel_c", 21.5, 18.95, 1), ("coal_hatch", 18.6, 21.43, 0),
    # Candle maker V.
    ("candle_rack", 10.75, 23.45, 0), ("post_candle", 12.6, 23.58, 0),
    # The Cleric's court.
    ("sick_bench", 36.16, 15.94, 4), ("sick_blanket", 36.14, 15.96, 4), ("loose_board", 34.5, 14.5, 3), ("straw_bed_b", 39, 18.6, 1), ("straw_bed_b", 32.72, 16.68, 1), ("garden_wall", 35, 20, 0), ("barrel_b", 32.52, 19.45, 0), ("basket_a", 32.35, 20.1, 0), ("bucket", 32.5, 20.5, 1),
    # Forge alley: the cooper's work, and the forge's own coal and wood.
    ("hoop_fire", 8.8, 9.75, 0), ("shave_horse", 8.7, 11.1, 1), ("barrel_a", 8.95, 12.3, 0), ("barrel_a", 8.45, 14.95, 0), ("barrel_c", 8.55, 15.75, 1), ("barrel_b", 8.45, 16.65, 0), ("barrel_a", 8.5, 17.4, 2), ("coal_sack_a", 10.6, 9.4, 0), ("coal_sack_b", 8.4, 8.9, 1),
    # Wall foot: the west tip, G's wood and bucket, coal spilt at the yard's gate and heaped behind it.
    ("tip", 3.7, 26.2, 3), ("ash_heap", 3.8, 27.7, 0), ("bucket", 6.7, 23.35, 0), ("wood_stack", 4.2, 23.4, 0), ("coal_heap", 6.98, 27.4, 0, 0.5), ("coal_heap", 6.0, 30.6, 0), ("coal_heap", 6.1, 34.0, 2),
    # Sewer yard: the drain rakers' steps and rakes, the south tip. Privies in the bay behind P. Lodging house Z.
    ("raker_gate", 34, 34.05, 0), ("rakes", 35.0, 30.02, 0), ("tip", 32.65, 34.5, 3), ("drain_mouth", 37.6, 30, 0), ("plank_walk_drain", 37.5, 32.6, 0), ("muck_heap", 35.5, 30.9, 0),
    ("ash_heap", 29.4, 30.5, 0), ("post_bed", 30.6, 33.8, 0),
    # The tanners' bank over the drain.
    ("bank_edge", 0, 0, 0), ("vat_a", 40.3, 32.15, 0), ("vat_b", 42.8, 32.2, 0), ("vat_c", 45.1, 32.15, 0), ("hide_frame", 40.3, 31.0, 0), ("hide_frame", 42.05, 31.0, 0), ("hide_beam", 43.66, 31.05, 5), ("barrel_b", 46.5, 31.6, 0),
    # The common oven's back in house U. It stays when U is cut.
    ("ward_oven", 23, 30.5, 3),
    # The old chapel's front door, which is not seen: the key's line of light goes round it.
    ("chapel_door", 33.55, 15.46, 0)]
# Smoking vents on the house fronts: x, z, quarter turns and the house, which takes both away when it is cut.
VENTS = [(21, 19.6, 3, "A"), (18.6, 24, 2, "T"), (32, 18.8, 3, "D"), (33, 28.6, 3, "P"), (23, 32.6, 3, "U")]
# Other smoke, from the chimneys and yards: x, height, z and the house that takes it away.
SMOKE = [(20.8, 1.2, 24.75, "T"), (6, 5.2, 4, "J"), (8.85, 0.9, 9.7, ""), (38, 6.5, 5.6, ""), (23.5, 15.3, 30.5, "U"), (33.2, 0.9, 52.5, ""), (18.4, 0.5, 26.7, "T")]
# Flat dirt on the paving: name, x, z, quarter turns.
DIRT = [("puddle_a", 24.7, 14.1, 0), ("puddle_b", 21.9, 16.6, 1), ("puddle_a", 22.2, 24.9, 0), ("puddle_a", 26.3, 26.6, 2), ("puddle_a", 17, 22.9, 2), ("puddle_a", 30.6, 22.9, 0), ("puddle_b", 36.9, 17.9, 0), ("puddle_b", 33.6, 26.6, 1), ("puddle_c", 9.7, 19.2, 1),
        ("grime_edge", 26, 8.4, 1), ("grime_edge", 26, 11.2, 1), ("grime_edge", 26, 18.6, 1), ("grime_edge", 12.5, 21, 0), ("grime_edge", 16.5, 21, 0), ("grime_edge", 14.5, 24, 2), ("grime_edge", 18, 24, 2), ("grime_edge", 29, 26.6, 1), ("grime_edge", 30.8, 21, 0),
        ("grime_edge", 33.4, 14, 0), ("grime_edge", 36, 14, 0), ("grime_edge", 32, 17.4, 3), ("grime_edge", 8, 9.5, 3), ("grime_edge", 8, 12.6, 3), ("grime_edge", 11, 11, 1), ("grime_edge", 11, 14.2, 1), ("grime_edge", 11, 19, 1), ("grime_edge", 33, 26, 3), ("grime_edge", 35, 25.6, 1),
        ("puddle_a", 41.2, 31.3, 0),
        ("paving_gap_a", 22.6, 10.4, 0), ("paving_gap_b", 24.3, 19.2, 1), ("paving_gap_a", 26.8, 24.2, 2), ("paving_gap_b", 33.4, 18.6, 0), ("paving_gap_a", 38.2, 19.4, 1), ("paving_gap_b", 16.4, 21.9, 0)]
# Soot, awnings and ladders on the house fronts: name, x, height, z, quarter turns and the house that takes them away.
# The privies lean on house P.
FRONTS = [("privy", 30.0, 0, 30.55, 0, "P"), ("privy", 31.15, 0, 30.55, 0, "P"), ("soot_streak_a", 21, 2.35, 17.6, 3, "A"), ("soot_streak_a", 26, 2.3, 19.4, 1, "D"), ("soot_streak_a", 20, 2.3, 25.25, 3, "T"), ("soot_streak_a", 29, 2.3, 27.2, 1, "P"), ("soot_streak_a", 34.2, 2.35, 14, 0, "M"), ("soot_streak_a", 8, 2.3, 18.2, 3, "G"),
          ("soot_streak_a", 11, 2.3, 16.5, 1, "A"), ("soot_streak_a", 35, 2.3, 27.6, 1, "Q"), ("soot_streak_a", 32, 2.3, 17.2, 3, "D"), ("soot_streak_b", 28.2, 4.4, 21, 0, "D"),
          ("ladder", 26, 0, 11.4, 1, "E"),
          # Trade signs without words,.
          ("sign_barrel", 8, 3.8, 10.9, 3, "K"), ("sign_shirt", 20, 3.1, 24.3, 3, "T"), ("sign_loaf", 23, 3.1, 29.35, 3, "U"), ("sign_sack", 31.6, 3.4, 21, 0, "D"), ("sign_seal", 21, 3.0, 7.5, 3, "C"), ("sign_hide", 41.6, 3.2, 30, 0, "R"), ("sign_hide", 35.6, 3.2, 30, 0, "Q")]
SOUTH_FRONT, SOUTH_BACK = ("south1_N", "south3_Q"), ("south2_O", "south5_N")
# Pieces over the street: name, x, height, z, quarter turns, the houses that hold them, and whether they fade over the party.
OVERHEAD = [("covered_bridge", 21, 7.6, 7.95, 0, "CE", True), ("plank_bridge", 21, 5.4, 12.9, 0, "AE", True), ("washing_line_5a", 21, 6.2, 16.4, 0, "AD", True), ("washing_line_5b", 21, 8.4, 10.6, 0, "AE", True),
            ("cable_5", 21, 7.6, 14.4, 0, "AE", False), ("cable_5", 21, 9.2, 18.6, 0, "AD", False), ("washing_line_4a", 16.5, 5.8, 20.5, 1, "AT", True), ("washing_line_4c", 11.6, 6.6, 20.5, 1, "AV", True),
            ("cable_3", 13.8, 5.2, 21, 1, "AT", False), ("washing_line_4b", 30.5, 5.8, 20.5, 1, "DP", True), ("cable_3", 8, 5.6, 13.5, 0, "KA", False), ("washing_line_4a", 7.5, 6.4, 17, 0, "GA", True),
            ("cable_3", 8, 7.2, 10.4, 0, "KA", False), ("washing_line_4c", 32, 5.6, 26, 0, "PQ", True), ("washing_line_5c", 20, 5.7, 26.6, 0, "TP", True),
            # Over the south street.
            ("washing_line_4a", 32, 6.4, 43, 0, SOUTH_FRONT, True), ("washing_line_4c", 32, 9.2, 45.2, 0, SOUTH_FRONT, True), ("washing_line_4b", 32, 7.2, 50.5, 0, SOUTH_BACK, True)]
# On the south street, from its middle and its north end: name, x, z, quarter turns.
SOUTH_THINGS = [("refuse_heap", -1.45, 3.4, 0), ("barrel_a", 1.55, 7.2, 0), ("barrel_c", 1.6, 8.0, 1), ("crate_a", -1.6, 9.4, 1), ("puddle_a", 0.3, 4.4, 0), ("puddle_b", -0.3, 11.5, 1), ("grime_edge", 2, 2, 1), ("grime_edge", 2, 8, 1), ("grime_edge", -2, 5, 3), ("grime_edge", -2, 11, 3)]
# What stands in the way beside the pieces: name, corner x, z, width, depth and height.
THINGS = [("Stalls", 27.55, 24, 1.1, 4.7, 1), ("Porch", 32.63, 14, 1.84, 1.5, 2), ("Oven", 23, 29.4, 0.6, 2.2, 1.5), 
          ("AlleyStop", 37, 15.05, 3, 0.8, 0.7), ("AlleySide", 36.9, 13.8, 0.5, 1.7, 0.7), 
          ("WashLeaf", 19.95, 27.2, 0.6, 1.0, 2), ("SewerPit", 33, 34.1, 2, 1.9, 1), ("Privies", 29.4, 30, 2.4, 1.2, 2), ("Drain", 36, 29.9, 3.2, 6.2, 1), ("Tannery", 39.2, 30, 7.8, 3, 1), ("LampPost", 21.07, 20.25, 0.7, 0.7, 1)]
# Pieces nobody bumps into: flat, over the head, on another piece, or inside a box of THINGS. All others get a collider cut to their outline.
WALKED_OVER = {"old_road", "gutter_run", "garden_wall", "bank_edge", "drain_mouth", "plank_walk_drain", "raker_gate", "chapel_door", "ward_oven", "sick_blanket", "loose_board", "hang_rope",
               "trestle_a", "trestle_b", "vat_a", "vat_b", "vat_c", "hide_frame", "hide_beam"}
# Metres across under which a piece stops nobody. A sign's post is 0.1 m.
SMALL = 0.08
# Small fires and lamps at work: name, x, height, z, reach, strength and how yellow.
GLOWS = [("WashRoom", 19.4, 1.3, 25.5, 4.8, 3.0, 0.66), ("WashDoor", 19.1, 1.4, 26.7, 2.8, 3.0, 0.62), ("Hoops", 9.1, 1.1, 9.8, 4.8, 3.0, 0.6), ("Foundry", 38, 1.8, 6.4, 7.0, 2.0, 0.45), ("Oven", 23.85, 0.72, 30.5, 4.8, 3.0, 0.6), ("CooperShop", 8.4, 1.8, 11.2, 4.6, 2.8, 0.68), ("Tanners", 42.5, 1.6, 30.9, 4.5, 1.4, 0.66),
         # Lit windows that light the street before them: the corn store, the tavern's corner, and both sides of the sewer yard.
         ("WindowD", 29.6, 2.2, 21.9, 4.6, 1.7, 0.86), ("WindowA", 22.3, 2.0, 18.6, 4.5, 1.4, 0.86), ("WindowQ", 36.8, 1.7, 30.8, 5.5, 3.0, 0.86), ("WindowZ", 32.8, 1.7, 35.0, 5.5, 2.8, 0.86)]


# How the light of an open fire moves.
FIRELIGHT = 'script = ExtResource("flicker")\nEnergySwing = 0.28\nRangeSwing = 0.05\nRate = 1.9\nGutterInterval = Vector2(2, 5)\n'


# When each house was built: tint and houses. The chapel is the ground floor of M, with timber floors built on later. The tavern has its own colours.
AGES = {"OldStone": ((1.15, 1.08, 1.04), "DFR"), "OldTimber": ((1.05, 1.0, 0.94), "BCTUNOKQ"), "GuildBrick": ((0.88, 0.8, 0.78), "EPWX"), "LateBoards": ((0.87, 0.9, 0.93), "JGSVLYZ")}


# The ward's people, without words: name, sprite, clip, x, z, and the way they face (1 east, -1 west, or x and z). Each has a sprite of their own: design/story-characters/ward/looks.
PEOPLE = [
    # Tavern street: a queue along the wall south of the pass clerk's hatch, two outside the tavern.
    ("warden", "garrison_halberd", "stand", 22.0, 0.4, (0, 1)), ("pass1", "ward_pass_man", "stand", 21.55, 9.1, -1), ("pass2", "ward_pass_gran", "stand", 21.6, 9.72, -1), ("pass3", "ward_pass_elder", "stand", 21.55, 10.35, -1), ("drinker", "townsfolk_3", "stand", 25.0, 12.3, -1), ("mate", "ward_mate", "stand", 24.4, 13.1, 1), ("sweeper", "townsfolk_1", "sweep", 22.1, 16.9, 1),
    # The square: market, pump and washhouse.
    ("child", "ward_child", "work", 22.5, 24.4, 1), ("stallholder", "ward_stallholder", "work", 28.78, 27.35, -1), ("foodseller", "ward_foodseller", "stand", 28.78, 25.2, -1), ("buyer", "ward_customer", "stand", 11.95, 22.95, (-1, 1)),
    ("washer", "ward_washer", "work", 21.32, 24.15, -1), ("washer2", "ward_washer_2", "work", 21.32, 25.05, -1), ("laundress", "ward_laundress", "hang", 20.7, 28.35, (1, -1)), ("pumpgirl", "townsfolk_2", "pump", 25.75, 23.87, (-1, 1)),
    # At the bakehouse's door and its warm wall. The beggars sit away from the square: at the end of the cooper's alley, and under house E's lantern.
    ("beggar", "ward_beggar", "work", 8.85, 19.75, 1), ("blind", "ward_blind", "stand", 25.1, 10.0, -1), ("dough", "ward_dough_girl", "stand", 25.3, 28.1, 1), ("idler", "ward_idler", "warm", 23.6, 28.75, -1),
    # The guild store.
    ("storeman", "ward_storeman", "stand", 25.72, 21.55, 1), ("porter2", "ward_porter_2", "stand", 31.65, 22.05, -1),
    # The cooper, the wall foot and the coal yard's gate.
    ("cooper", "ward_cooper", "work", 8.5, 12.85, (1, -1)), ("coopermate", "ward_cooper_helper", "stand", 8.6, 14.0, 1), ("neighbour", "ward_neighbour", "stand", 7.3, 23.85, 1), ("home_child", "ward_home_child", "stand", 7.8, 23.45, -1), ("tipgirl", "ward_tip_girl", "stand", 4.85, 25.35, -1), ("coalman", "ward_coalman", "shovel", 7.5, 26.65, (-1, 1)),
    # The Cleric's court.
    ("cleric", "cleric", "tend", 35.43, 16.67, (1, -1)), ("sick", "ward_sick", "lie", 36.12, 15.98, (1, -1)), ("waiting1", "ward_bride", "stand", 37.85, 14.65, -1), ("waiting2", "ward_tooth_child", "stand", 39.05, 14.62, -1), ("waiting3", "ward_foundry_1", "cough", 39.55, 14.58, -1), ("waiting4", "ward_rope_beggar", "work", 32.85, 18.0, 1),
    # By what is left of the king's garden wall.
    ("stone_woman", "ward_goodwife", "stand", 37.9, 21.2, -1),
    # The drain raker wades below the planks, by the west bank, near enough for the party on the bank to talk to him. Two tanners over the water.
    ("raker", "ward_raker", "work", 36.8, 33.6, (-0.3, 1)), ("tanner1", "ward_tanner", "scrape", 43.55, 31.5, (1, -1)), ("tanner2", "ward_tanner_2", "stir", 40.95, 31.5, (-1, 1))]
# They lie, sit or have both hands on a thing, so they do not turn to the one who talks to them.
STAY_AT = {"lie", "work", "hang", "pump", "shovel", "scrape", "stir", "tend"}
# The pixel of their picture where the hands are on the work, with its row: the thing is on the ground, so they keep to it as the view turns (HandFit.cs). The sick man's is his head on the bolster.
WORKS = {"laundress": (80, 60), "pumpgirl": (78, 58), "washer": (84, 74), "washer2": (84, 74), "stallholder": (82, 62), "cooper": (83, 66), "tanner1": (88, 66), "tanner2": (92, 66), "coalman": (102, 88), "cleric": (86, 70), "sick": (36, 90)}
# What moves with a clip: node, model, whose clip, x, height, z, quarter, axis and the degrees in each picture.
CLIP_PARTS = [("PumpLever", "pump_lever", "pumpgirl", 25.257, 1.12, 24.323, 4, (0, 0, 1), (-22, -28, -40, -54, -62, -58, -46, -32, -24)),
              ("HangSheet", "hang_sheet", "laundress", 20.7, 0.955, 28.35, 4, (1, 0, 0), (0, 2, -3, 2.5, -3.5, 2, 1, -1, -2, -2.5, 2, 3.5, -2, 1))]
# Before the trades had clips of their own, until Anthony has said yes to the new looks:
#   ("laundress", "ward_laundress", "stand", 20.75, 23.9, 1), ("pumpgirl", "ward_girl", "stand", 23.75, 25.0, 1), ("porter", "townsfolk_3", "stand", 32.1, 21.9, -1),
#   ("cooper", "ward_stallholder", "work", 9.3, 11.2, -1), ("coopermate", "townsfolk_3", "stand", 9.2, 12.5, -1), ("waiting3", "townsfolk_3", "stand", 39.55, 14.95, -1),
#   ("raker", "townsfolk_1", "sweep", 35.2, 31.4, 1), ("tanner1", "townsfolk_3", "stand", 42.7, 31.35, -1), ("tanner2", "ward_stallholder", "work", 45.25, 31.45, 1),
#   ("idler", "townsfolk_1", "stand", 23.42, 28.85, -1), ("coalman", "townsfolk_3", "stand", 7.6, 27.0, -1), and nobody carried dough.
#   carrier townsfolk_2, clip "carry" both ways, 23.0, 8.6 to 23.0, 23.2 to 22.45, 25.4. Walking porter townsfolk_3 with his own walk. crowd1 and crowd5 townsfolk_3, crowd3 townsfolk_1, all "stand".
# The two who walk. ThereAndBack goes along the marks and back; CODE_HOWTO.md has the settings.
CHILD = """[node name="ChildPump" type="Marker3D" parent="People"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 22.5, 0, 24.4)
script = ExtResource("pose_mark")
Clip = &"work"
Facing = Vector2(1, 0)

[node name="ChildTurn" type="Marker3D" parent="People"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 24.9, 0, 22.7)

[node name="ChildStall" type="Marker3D" parent="People"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 26.9, 0, 23)

[node name="child" parent="People" node_paths=PackedStringArray("Path") instance=ExtResource("person")]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 22.5, 0, 24.4)
PersonId = &"child"
ReachSize = Vector3(1.2, 1, 1.2)
Definition = ExtResource("who_ward_child")
IdleClip = &"work"
Path = [NodePath("../ChildPump"), NodePath("../ChildTurn"), NodePath("../ChildStall")]
ThereAndBack = true
WalkSpeed = 1.0
PauseSeconds = 4.0
Facing = Vector2(1, 0)
"""
# The one brings water from the pump to the washhouse. The other brings sacks from the guild store to the stair. Both go back empty.
CARRIER = """[node name="CarryPump" type="Marker3D" parent="People"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 23.35, 0, 25.4)

[node name="CarryWash" type="Marker3D" parent="People"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 21.6, 0, 25.8)

[node name="carrier" parent="People" node_paths=PackedStringArray("Path") instance=ExtResource("person")]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 23.35, 0, 25.4)
PersonId = &"carrier"
Definition = ExtResource("who_ward_carrier")
WalkClip = &"carry"
Path = [NodePath("../CarryPump"), NodePath("../CarryWash")]
ThereAndBack = true
WalkSpeed = 0.82
WalkBackSpeed = 0.97
PauseSeconds = 4.0
StillFrame = 4

[node name="PortStore" type="Marker3D" parent="People"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 27.4, 0, 21.95)

[node name="PortDoor" type="Marker3D" parent="People"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 27.2, 0, 23.25)

[node name="PortSquare" type="Marker3D" parent="People"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 24.4, 0, 23.2)

[node name="PortRoad" type="Marker3D" parent="People"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 23.75, 0, 20.5)

[node name="PortCorner" type="Marker3D" parent="People"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 23.75, 0, 10.8)

[node name="PortStair" type="Marker3D" parent="People"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 24.2, 0, 9.0)

[node name="porter" parent="People" node_paths=PackedStringArray("Path") instance=ExtResource("person")]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 27.4, 0, 21.95)
PersonId = &"porter"
Definition = ExtResource("who_ward_porter")
WalkClip = &"carry"
WalkSpeed = 0.98
WalkBackSpeed = 1.11
StillFrame = 4
Path = [NodePath("../PortStore"), NodePath("../PortDoor"), NodePath("../PortSquare"), NodePath("../PortRoad"), NodePath("../PortCorner"), NodePath("../PortStair")]
ThereAndBack = true
PauseSeconds = 4.0
"""
# Those who stand behind their goods or the rope, and how wide the box is in which the party can talk to them.
FAR = {"waiting1": (0.9, 3.7), "crowd0": (0.9, 3.5), "waiting2": (0.7, 3.5), "waiting3": (1.4, 3.6), "raker": (4, 4), "cleric": (2.6, 3), "pumpgirl": (1.4, 2), "washer": (2, 0.5), "stallholder": (4, 2), "foodseller": (4, 2), "cooper": (3.4, 2), "warden": (4, 7)}
# Things the player can look at: name, x, z, and the box in which the key works. WARD_HOOKS.md says how each gets its words.
EXAMINED = [("look_tavern", 21.4, 14.4, 2, 2), ("look_hatch", 21.4, 8.3, 1.4, 1.2), ("look_stair", 24.0, 7.4, 1.6, 1.4), ("look_fallen_stair", 26, 15, 2, 2), ("look_gutter", 23.7, 19, 1.4, 2), ("look_pump", 24.4, 26.1, 1.6, 1.4),
         ("look_oven", 23.8, 30.6, 1.6, 2), ("look_store", 27.4, 21.3, 1.8, 1.6), ("look_hoist", 30.2, 21.2, 1.4, 1.4), ("look_cooper", 9.2, 10.6, 1.8, 2), ("look_candles", 11.2, 22.9, 2, 1.6), ("look_wall_tip", 4.7, 26.0, 1.6, 2), ("look_coal_gate", 5.6, 27.9, 2, 1.4),
         ("look_chapel", 33.55, 15.9, 2, 1.6), ("look_privies", 30.6, 31.4, 2, 1.4), ("look_yard_tip", 32.9, 32.3, 1.2, 1), ("look_drain", 35.7, 32, 1.6, 1.8), ("look_cart", 38.9, 22, 1.6, 2)]
# The story's own nodes, named and set as STORY_STEPS.md asks. The field gives them their words and their steps by name.
TRIGGERS = [("ward_3", 34, 19.55, 3, 0.9), ("ward_4", 34, 21.2, 3, 1.4), ("ward_6", 34.5, 33.5, 2.6, 1.2), ("drain_arch", 34.5, 33.5, 2.6, 1.6), ("outer_wall", 4.0, 24.2, 1.8, 1.5)]
WAY_OUT = [(36.4, 17.7), (35.0, 18.6), (33.9, 19.2), (33.5, 19.7), (33.3, 20.6), (33.3, 21.7)]
FRIEND = "".join(f"""[node name="FriendWay{i}" type="Marker3D" parent="People"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, 0, {z})

""" for i, (x, z) in enumerate(WAY_OUT)) + f"""[node name="friend" parent="People" node_paths=PackedStringArray("MovesAlong") instance=ExtResource("person")]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 36.81, 0, 15.99)
PersonId = &"friend"
HeroId = &"friend"
IdleClip = &"sit"
RiseClip = &"get_up"
MovesAfter = "ward_3_cleric"
MovesAlong = [{", ".join(f'NodePath("../FriendWay{i}")' for i in range(len(WAY_OUT)))}]
MovedFacing = Vector2(1, -1)
MoveSpeed = 2.4
Facing = Vector2(-1, 0)
"""
# Where the Player stands beside the Cleric, where they meet the Friend outside the court, and where the boys stand for the map at the sewer steps, clear of the rakers' gate for the street camera: name, id, x, z, facing.
TALK_MARKS = [("ClericMark", "cleric_side", 34.81, 17.29, (1, -1)), ("CourtMark", "court_player", 34.0, 21.0, (-1, 1)), ("MapMark", "map", 34.93, 31.67, (-1, 1)), ("MapFriendMark", "map_friend", 34.22, 32.38, (1, -1))]
# The dough carrier comes along the back lane to the common oven and goes back without the board.
DOUGH = """[node name="DoughLane" type="Marker3D" parent="People"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 29.4, 0, 33.2)

[node name="DoughTurn" type="Marker3D" parent="People"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 24.4, 0, 33.2)

[node name="DoughOven" type="Marker3D" parent="People"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 24.3, 0, 30.6)
script = ExtResource("pose_mark")
Clip = &"hold"
Facing = Vector2(-1, 0)

[node name="doughcarrier" parent="People" node_paths=PackedStringArray("Path") instance=ExtResource("person")]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 29.4, 0, 33.2)
PersonId = &"doughcarrier"
Definition = ExtResource("who_ward_oven_woman")
WalkClip = &"carry"
Path = [NodePath("../DoughLane"), NodePath("../DoughTurn"), NodePath("../DoughOven")]
ThereAndBack = true
WalkSpeed = 0.78
WalkBackSpeed = 0.88
StillFrame = 0
PauseSeconds = 5.0
"""
# Foundry hands stand among them.
CROWD = [("ward_blind_man", "ward_rope_smith"), ("ward_girl", "ward_rope_founder"), ("ward_rope_maid", "ward_foundry_2"), ("ward_rope_child", "ward_rope_widow"), ("ward_rope_woman", "ward_rope_cowl"), ("ward_rope_aunt", "ward_rope_trader"), ("ward_rope_girl", "ward_rope_wife")]
# The first rows stand at the rope, where the default camera sees them. The rest fill the lane behind.
ROWS = [(38.35, 14.62), (37.8, 13.8), (38.55, 13.82), (39.15, 13.9)] + [(37.5 + 0.95 * (i % 2) + 0.1 * (i // 2 % 2), 13.15 - 1.05 * (i // 2) - 0.4 * (i % 2)) for i in range(10)]
FOUNDRY = {5: ("ward_foundry_2", "cough")}
PEOPLE += [(f"crowd{i}", *FOUNDRY.get(i, (who, "stand")), x, z, -1 if i < 4 else (1, -1)[(i // 2 + i) % 2]) for i, (who, (x, z)) in enumerate(zip([w for pair in CROWD for w in pair], ROWS))]


def model(name):
    """The finished house in place of its block, once its scene is in the ward folder: scene, storeys, roof."""
    name = STANDINS.get(name, name.split("_")[-1])
    scene = "tavern" if name == "A" else f"house_{name.lower()}"
    path = os.path.join(WARD, scene + ".tscn")
    if not name.isupper() or not os.path.exists(path): return None
    text = open(path, encoding="utf-8").read()
    return scene, ["foot"] + [f"floor_{i}" for i in range(9) if f'name="floor_{i}"' in text], "roof"


def picture():
    g = [["#"] * W for _ in range(H)]

    def rect(x, z, w, d, c):
        for j in range(z, z + d):
            for i in range(x, x + w): g[j][i] = c
    for r in ((21, 0, 4, 7), (21, 7, 5, 14), (20, 21, 9, 8), (8, 21, 12, 3), (29, 21, 10, 3), (32, 14, 8, 6), (33, 20, 2, 1)): rect(*r, ":")
    for r in ((39, 30, 7, 3), (29, 30, 3, 2), (8, 8, 3, 13), (3, 23, 7, 5), (33, 24, 2, 6), (23, 29, 2, 5), (25, 32, 7, 2), (32, 30, 7, 6), (37, 6, 2, 8)): rect(*r, ",")
    rect(36, 30, 3, 6, "~"); rect(32, 36, 7, 4, " "); rect(33, 34, 2, 2, " ")
    g[11][21], g[8][9], g[33][34], g[23][5], g[26][20], g[15][33] = "A", "B", "C", "D", "E", "F"
    g[14][33] = "#"  # Under the chapel's porch.
    head = "screen: w1_ward\nbiome: ward\nseed: 72001\nstart: A\nfloor: 0\nexit: A -> w2_tavern:A door w\nexit: B -> w3_forge:A door n\nexit: C -> title hatch s\nexit: D -> w5_neighbour:A door n open\nexit: E -> w6_washhouse:A door w open\nexit: F -> w7_chapel:A door n open\n\n"
    level = lambda x, z: str(CLIMB[z]) if z < len(CLIMB) and 21 <= x < 25 and CLIMB[z] else "."
    return head + "\n".join("".join(r).rstrip() for r in g) + "\n\n" + "\n".join("".join(level(x, z) for x in range(W)) for z in range(H)) + "\n"


class Scene:
    def __init__(self):
        self.subs, self.nodes, self.sizes, self.exts = [], [], {}, []

    def res(self, kind, key, body):
        if (kind, key) not in self.sizes:
            self.sizes[kind, key] = f"{kind[:3].lower()}_{len(self.sizes)}"
            self.subs.append(f'[sub_resource type="{kind}" id="{self.sizes[kind, key]}"]\n{body}\n')
        return f'SubResource("{self.sizes[kind, key]}")'

    def ext(self, name, kind="ArrayMesh", ending=".res"):
        line = f'[ext_resource type="{kind}" path="res://assets/models/scenery/ward/{name}{ending}" id="{name}"]\n'
        if line not in self.exts: self.exts.append(line)

    def piece(self, node, parent, name, at, turns=0, extra="", size=1):
        self.ext(name)
        basis = ("1, 0, 0, 0, 1, 0, 0, 0, 1", "0, 0, -1, 0, 1, 0, 1, 0, 0", "-1, 0, 0, 0, 1, 0, 0, 0, -1", "0, 0, 1, 0, 1, 0, -1, 0, 0", "0.7071, 0, 0.7071, 0, 1, 0, -0.7071, 0, 0.7071", "-0.7071, 0, 0.7071, 0, 1, 0, -0.7071, 0, -0.7071")[turns]
        if size != 1: basis = ", ".join(f"{float(v) * size:g}" for v in basis.split(","))
        self.nodes.append(f'[node name="{node}" type="MeshInstance3D" parent="{parent}"{extra}]\ntransform = Transform3D({basis}, {at[0]:g}, {at[1]:g}, {at[2]:g})\n{"cast_shadow = 0" + chr(10) if name in UNSHADOWING else ""}mesh = ExtResource("{name}")\n')

    def face(self, node, parent, name, side, at, start, length, y=0):
        """A length of the outer wall's front, along the side of a block that faces n, s, e or w."""
        self.ext(name)
        k = length / 4
        rows, spot = {"e": (f"1, 0, 0, 0, 1, 0, 0, 0, {k:g}", (at - 3.28, start)), "w": (f"-1, 0, 0, 0, 1, 0, 0, 0, {-k:g}", (at + 3.28, start + length)),
                      "s": (f"0, 0, {-k:g}, 0, 1, 0, 1, 0, 0", (start + length, at - 3.28)), "n": (f"0, 0, {k:g}, 0, 1, 0, -1, 0, 0", (start, at + 3.28))}[side]
        self.nodes.append(f'[node name="{node}" type="MeshInstance3D" parent="{parent}"]\ntransform = Transform3D({rows}, {spot[0]:g}, {y:g}, {spot[1]:g})\nmesh = ExtResource("{name}")\n')

    def look(self, name):
        if name in ROOMS:
            c = ROOMS[name]
            return self.res("ShaderMaterial", name, f'shader = ExtResource("cut_room")\nshader_parameter/albedo = Color({c[0]}, {c[1]}, {c[2]}, 1)\nshader_parameter/planks = ExtResource("planks")\nshader_parameter/reach = ExtResource("reach")' + (f"\nshader_parameter/grain = {GRAIN[name]}" if name in GRAIN else "") + ('\nshader_parameter/woven = true\nshader_parameter/cloth = ExtResource("household_atlas")' if name.startswith("bed_") else "") + ("\nshader_parameter/hidden_within = 1.2" if name == "room_cap" else ""))
        c = LOOKS[name]
        return self.res("StandardMaterial3D", name, f"albedo_color = Color({c[0]}, {c[1]}, {c[2]}, 1)\nmetallic_specular = 0.1")

    def glow(self): return self.res("StandardMaterial3D", "glow", "shading_mode = 0\nalbedo_color = Color(1, 0.68, 0.32, 1)")

    def dark(self): return self.res("StandardMaterial3D", "dark", "shading_mode = 0\nalbedo_color = Color(0.022, 0.022, 0.026, 1)")

    def mesh(self, name, parent, size, at, mat, prism=False, turn=False, extra=""):
        s = ", ".join(f"{v:g}" for v in size)
        m = self.res("PrismMesh" if prism else "BoxMesh", (s, mat), f"material = {mat}\nsize = Vector3({s})")
        basis = "0, 0, 1, 0, 1, 0, -1, 0, 0" if turn else "1, 0, 0, 0, 1, 0, 0, 0, 1"
        self.nodes.append(f'[node name="{name}" type="MeshInstance3D" parent="{parent}"]\ntransform = Transform3D({basis}, {at[0]:g}, {at[1]:g}, {at[2]:g})\n{extra}mesh = {m}\n')

    def body(self, name, parent, size, at):
        s = ", ".join(f"{v:g}" for v in size)
        shape = self.res("BoxShape3D", s, f"size = Vector3({s})")
        self.nodes.append(f'[node name="{name}" type="StaticBody3D" parent="{parent}"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {at[0]:g}, {at[1]:g}, {at[2]:g})\ncollision_mask = 0\n')
        self.nodes.append(f'[node name="Shape" type="CollisionShape3D" parent="{parent + "/" if parent != "." else ""}{name}"]\nshape = {shape}\n')


def rim():
    """Houses past the map, so that the ward goes on whichever way the camera turns."""
    r, out = random.Random(9), []
    for z0, z1 in ((-19, -10), (-32, -23), (53, 60), (64, 73)):
        x = 3
        while x < 76:
            w = r.randint(5, 8)
            if not (z1 <= 0 and x + w > 21 and x < 25): out.append((x, z0, w - 0.3, z1 - z0 - 0.3))
            x += w
    for x0, x1 in ((60, 67), (71, 80)):
        z = 0
        while z < 43:
            d = r.randint(6, 9); out.append((x0, z, x1 - x0 - 0.3, d - 0.3)); z += d
    near = []
    # The first ring borrows the models. The rows behind it stand in the haze as blocks.
    for z0, line in ((-9.5, "PZBEOZPXE"), (43, "BZPEOYBXLZP")):
        x = 3
        for c in line:
            h = next(h for h in HOUSES if h[0] == c)
            if x < 54 and not (z0 < 0 and x + h[3] > 20.7 and x < 25.3) and not any(x < b[1] + b[3] and x + h[3] > b[1] and (-0.4 - h[4] < b[2] + b[4] and b[2] < -0.4 if z0 < 0 else b[2] + b[4] > z0 and b[2] < z0 + h[4]) for b in HOUSES): near.append((f"rim{len(near)}_{c}", x, z0 if z0 > 0 else -0.4 - h[4], *h[3:]))
            x = 25.5 if z0 < 0 and 12 < x + h[3] < 25.5 and x + h[3] + 5 > 20.7 else x + h[3] + 0.3
    z = 0
    for c in "ZPBUEXO":
        h = next(h for h in HOUSES if h[0] == c)
        # The lane behind the cart runs on between them.
        if z < 24.2 and z + h[4] > 20.6: z = 24.2
        if z < 43: near.append((f"rim{len(near)}_{c}", 47.4, z, *h[3:]))
        z += h[4] + 0.3
    return near + [(f"far{i}", x, z, w, d, n := r.randint(4, 6) + (2 if x > 60 or z < -20 or z > 60 else 0), n * FLOOR + 5, r.choice(("timber", "brick", "plaster", "stone"))) for i, (x, z, w, d) in enumerate(out)]


def road():
    """The houses along the king's road and the south street. No other house past the map stands in their way."""
    like = {h[0]: h for h in HOUSES}
    return [(n, x, z, *like[n[-1]][3:]) for n, x, _, z in ROAD + SOUTH]


def past():
    """The houses past the map, less those in the way of the king's road and the south street."""
    south = [h for h in road() if h[0].startswith("south")]
    meets = lambda a, b: a[1] < b[1] + b[3] and b[1] < a[1] + a[3] and a[2] < b[2] + b[4] and b[2] < a[2] + a[4]
    street = ("", 32, 40, 4, 17)
    return [h for h in rim() if not (8 < h[1] < 34 and -40 < h[2] < -4) and not any(meets(h, o) for o in south + [street])]


ALL = HOUSES + past() + road()


def walled(name, side):
    """Whether another house stands against most of this side."""
    h = next(h for h in ALL if h[0] == name)
    x0, z0, x1, z1 = h[1], h[2], h[1] + h[3], h[2] + h[4]
    met = 0
    for o in ALL:
        if o is h: continue
        a, b, c, e = o[1], o[2], o[1] + o[3], o[2] + o[4]
        touch = {"N": b < z0 <= e + 0.1, "S": b - 0.1 <= z1 < e, "W": a < x0 <= c + 0.1, "E": a - 0.1 <= x1 < c}[side]
        if touch: met += max(0, min(x1, c) - max(x0, a)) / (x1 - x0) if side in "NS" else max(0, min(z1, e) - max(z0, b)) / (z1 - z0)
    return met > 0.5


def room(s, path, w, d, y, r, name=""):
    """What a cut house shows: the boards of its next storey, the stubs of its walls and a thin line for each inner one."""
    def box(n, x0, z0, x1, z1, h, look): s.mesh(n, path, (round(x1 - x0, 2), h, round(z1 - z0, 2)), (round((x0 + x1) / 2, 2), round(y + h / 2, 3), round((z0 + z1) / 2, 2)), s.look(look))
    t = 0.2
    box("Boards", t, t, w - t, d - t, 0.05, "room_floor")
    if y < 0.1:
        # Away from the streets the foot of a cut house goes black too, or its top edge shows as a pale line in the haze.
        for n, b in (("CapN", (-0.05, -0.05, w + 0.05, t + 0.05)), ("CapS", (-0.05, d - t - 0.05, w + 0.05, d + 0.05)), ("CapW", (-0.05, t, t + 0.05, d - t)), ("CapE", (w - t - 0.05, t, w + 0.05, d - t))):
            if not walled(name, n[-1]): box(n, *b, FOOT + 0.04, "room_cap")
            else:
                # Beside a street the foot keeps its stone, and only its top edge goes dark.
                x0, z0, x1, z1 = b[0] - 0.1 * (n[-1] == "W"), b[1] - 0.1 * (n[-1] == "N"), b[2] + 0.1 * (n[-1] == "E"), b[3] + 0.1 * (n[-1] == "S")
                s.mesh(n, path, (round(x1 - x0, 2), 0.04, round(z1 - z0, 2)), (round((x0 + x1) / 2, 2), FOOT + 0.02, round((z0 + z1) / 2, 2)), s.look("room_cap"))
    else:
        for n, b in (("WallN", (0, 0, w, t)), ("WallS", (0, d - t, w, d)), ("WallW", (0, t, t, d - t)), ("WallE", (w - t, t, w, d - t))): box(n, *b, FOOT, "room_wall")
    if min(w, d) < 2.2:
        box("Top", t, t, w - t, d - t, FOOT - 0.02, "room_floor")
        return
    along, long, deep = w >= d, max(w, d), min(w, d)
    n = max(1, round(long / 3.2))
    def put(name, a0, b0, a1, b1, h, look): box(name, *((a0, b0, a1, b1) if along else (b0, a0, b1, a1)), h, look)
    for i in range(1, n):
        at, gap = long * i / n + r.uniform(-.3, .3), r.uniform(0.5, max(0.6, deep - 1.5))
        for k, (a, b) in enumerate(((t, gap), (gap + 0.9, deep - t))):
            if b - a > 0.15: put(f"Inner{i}_{k}", at, a, at + (0.12 if name.isupper() else 0.07), b, 0.38 if name.isupper() else 0.16, "room_plaster" if name.isupper() else "room_wall")
    if name.isupper(): furnish(put, name, y, long, deep, n)


def furnish(put, name, y, long, deep, n):
    """Plain low shapes in each room of a cut house: a bed, a table with stools, a chest, a shelf. None is higher than the foot, so none hides the street."""
    r = random.Random(f"{name}{y:g}")
    for i in range(n):
        a0, a1 = long * i / n + 0.55, long * (i + 1) / n - 0.45  # clear of the inner walls, which stand up to 0.3 m off the even split
        if a1 - a0 < 1.2: continue
        far = r.random() < 0.5
        def item(what, a, b, wa, wb, h, look="room_wood"):
            if a + wa <= a1 and 0.3 <= b and b + wb <= deep - 0.3: put(f"{what}{i}", a, b, a + wa, b + wb, h, look)
        bed = 0.3 if far else deep - 0.3 - 1.0
        if a0 + 1.96 <= a1:
            # A headboard, a straw sack to lie on, a blanket that hangs over both sides, and a small pillow.
            item("Head", a0, bed, 0.08, 1.0, 0.44); item("Bed", a0 + 0.08, bed + 0.05, 1.82, 0.9, 0.2); item("Straw", a0 + 0.1, bed + 0.1, 0.7, 0.8, 0.26, "bed_sack")
            item("Blanket", a0 + 0.62, bed, 1.34, 1.0, 0.3, r.choice(("bed_brown", "bed_red", "bed_ochre"))); item("Pillow", a0 + 0.14, bed + 0.26, 0.3, 0.46, 0.34, "bed_sack")
        if deep < 3.4: continue
        chest = deep - 0.3 - 0.5 if far else 0.3
        item("Chest", a0 + r.uniform(0, 0.4), chest, 0.9, 0.5, 0.36)
        if deep < 4.4: continue
        t, b = a0 + r.uniform(0.1, 0.4), deep / 2 - 0.35 + r.uniform(-.2, .2)
        item("Table", t, b, 1.2, 0.7, 0.42); item("StoolA", t + 0.2, b - 0.45, 0.32, 0.32, 0.24); item("StoolB", t + 0.7, b + 0.83, 0.32, 0.32, 0.24)


# For a light close to people: it lights the stone and leaves out render layers 2 (the heroes) and 4 (the townsfolk), or their faces burn out.
# Shadows for the lamps of the streets: without them the light goes through walls and onto the black ground of cut houses, and nobody has a shadow.
LAMP_SHADOW = "shadow_enabled = true\nshadow_bias = 0.05\nshadow_normal_bias = 0.6\nshadow_blur = 0.7\ndistance_fade_enabled = true\ndistance_fade_begin = 60.0\ndistance_fade_shadow = 16.0\ndistance_fade_length = 6.0\n"
# The cheaper shadow, drawn in two halves instead of six sides, where it gives the same picture. At the other lamps it leaks onto the
# black ground or bends the shadows.
TWO_HALVES = ("WallLight4", "WallLight8", "GlowWashDoor", "HouseC0_0")


def lamp_shadow(node):
    return LAMP_SHADOW + ("omni_shadow_mode = 0\n" if node in TWO_HALVES else "")


# No person stands and no wall ends in their light, or another lamp hangs beside them. Each shadow costs frame time.
PLAIN_LAMPS = {"J0_0", "D1_0", "Stairr_0", "Stairr_1", "X0_0", "K0_1", "G0_1", "W0_0"}
UNSHADOWING = {"street_lamp", "wall_lantern"}  # Their own light burns inside them.
SPARES_PEOPLE = "light_cull_mask = 4294967285\n"


def spare_crowd(node):
    """A lamp close to the crowd at the rope lights the walls and leaves the people out, or their shirts burn out."""
    at = re.search(r"Transform3D\((.*?)\)", node)
    if 'type="OmniLight3D" parent="Lamps"' not in node or "light_cull_mask" in node: return node
    x, y, z = (float(v) for v in at[1].split(",")[-3:])
    return node + "light_cull_mask = 4294967293\n" if (x - 38.6) ** 2 + (z - 14.6) ** 2 < 3.6 ** 2 else node


def landmark():
    s, names, r = Scene(), [], random.Random(3)
    plain = s.res("StandardMaterial3D", "fill", 'albedo_color = Color(0.8, 0.8, 0.8, 1)\nalbedo_texture = ExtResource("fill_stone")\nroughness = 1.0\nmetallic_specular = 0.0\nuv1_scale = Vector3(0.5, 0.5, 0.5)\nuv1_triplanar = true\nuv1_world_triplanar = true\ntexture_filter = 0')
    for name, x, z, w, d, floors, ridge, look in ALL:
        base = next((h[2] for h in ROAD + SOUTH if h[0] == name), 3.5 if z < -10 else 2.0 if z < -0.5 else 0.0)
        node = "House" + (name if name.isupper() or len(name) > 1 else "Fill" + name.upper()); path = "Houses/" + node; names.append(node)
        eaves = 3.0 if name == "J" else floors * FLOOR
        made = model(name)
        parts, top = ([f"Model/{p}" for p in made[1]], f"Model/{made[2]}") if made else ([f"Floor{i}" for i in range(floors + 1)], "Roof")
        s.nodes.append(f'[node name="{node}" type="Node3D" parent="Houses" node_paths=PackedStringArray("Floors", "Lids", "Roof")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, {base:g}, {z})\nscript = ExtResource("house")\nSize = Vector3({w:g}, {ridge:g}, {d:g})\n'
                       + "Floors = [" + ", ".join(f'NodePath("{p}")' for p in parts) + "]\nLids = [" + ", ".join(f'NodePath("Lid{i}")' for i in range(floors + 1)) + f']\nRoof = NodePath("{top}")\nFootShade = ExtResource("foot_shade")\nTops = PackedFloat32Array({", ".join(f"{v:g}" for v in [FOOT] + [FOOT + (min(eaves, (i + 1) * FLOOR) if i + 1 < floors else eaves) for i in range(floors)])})\n')
        for i in range(floors + 1):
            s.nodes.append(f'[node name="Lid{i}" type="Node3D" parent="{path}"]\nvisible = false\n')
            o = 0 if i < 1 else min(0.45, 0.15 * (i - 1))
            if not name.startswith("far"): room(s, f"{path}/Lid{i}", w, d, 0 if i == 0 else min(eaves, i * FLOOR) if i < floors else eaves, r, name)
            else: s.mesh("Boards", f"{path}/Lid{i}", (w - 0.4, 0.05, d - 0.4), (w / 2, (FOOT if i == 0 else i * FLOOR) + 0.02, d / 2), s.look("room_floor"))
        if name.isupper(): s.body("Body", path, (w, 3, d), (w / 2, 1.5, d / 2))
        if made:
            scene = made[0] + ("_far" if name in {h[0] for h in ROAD} - set(NEAR) | {"south6_E"} else "")
            s.ext(scene, "PackedScene", ".tscn")
            s.nodes.append(f'[node name="Model" parent="{path}" instance=ExtResource("{scene}")]\n' + (f"transform = Transform3D(-1, 0, 0, 0, 1, 0, 0, 0, -1, {w}, 0, {d})\n" if name in TURNED or name[0] == "r" and z < 0 and name[-1] in "RTXZ" else ""))
            continue
        mat, lean = plain if name == "c" else s.look(look), 0.0
        for i in range(floors + 1):
            y0, y1 = (0, FOOT) if i == 0 else (FOOT, min(FLOOR, eaves) if floors > 1 else eaves) if i == 1 else ((i - 1) * FLOOR, i * FLOOR)
            o = 0 if i < 2 else min(0.45, 0.15 * (i - 1))
            size = (round(w + 2 * o, 2), round(y1 - y0, 2), round(d + 2 * o, 2)); at = (w / 2, (y0 + y1) / 2, d / 2)
            if i == 0 and not name.startswith("far"):
                s.nodes.append(f'[node name="Floor0" type="Node3D" parent="{path}"]\n')
                for n, b in (("N", (w, 0.2, w / 2, 0.1)), ("S", (w, 0.2, w / 2, d - 0.1)), ("W", (0.2, d - 0.4, 0.1, d / 2)), ("E", (0.2, d - 0.4, w - 0.1, d / 2))): s.mesh(n, f"{path}/Floor0", (b[0], FOOT, b[1]), (b[2], FOOT / 2, b[3]), s.look("foot"))
                continue
            s.mesh(f"Floor{i}", path, size, at, mat)
            if i > 1: s.mesh("Band", f"{path}/Floor{i}", (size[0] + 0.1, 0.16, size[2] + 0.1), (0, -size[1] / 2 + 0.08, 0), s.look("wood"))
            # Windows: few of them lit, and fewer higher up.
            if i >= 1:
                for side in range(4):
                    n = int((w if side % 2 == 0 else d) // 2)
                    for k in range(n):
                        lit = r.random() < (0.22 if i < 3 else 0.06)
                        if not lit and (name.startswith("far") or r.random() < 0.35): continue
                        t = (k + 0.5) / n
                        px, pz = [(t * w, d + o), (w + o, t * d), (t * w, -o), (-o, t * d)][side]
                        box = (0.55, 0.9, 0.06) if side % 2 == 0 else (0.06, 0.9, 0.55)
                        s.mesh(f"Pane{side}_{k}", f"{path}/Floor{i}", box, (round(px - w / 2, 2), round(-size[1] / 2 + 1.35, 2) if i > 1 else 0.25, round(pz - d / 2, 2)), s.glow() if lit else s.look("pane"))
            lean = o
        along = d > w and name not in ACROSS
        span, length = (w, d) if along else (d, w)
        s.mesh("Roof", path, (round(span + 2 * lean + 0.5, 2), ridge - eaves, round(length + 2 * lean + 0.3, 2)), (w / 2, (ridge + eaves) / 2, d / 2), s.look("roof"), prism=True, turn=not along)
        s.mesh("Chimney", path + "/Roof", (0.8, 3, 0.8), (round(-span * 0.25, 2), 0.6, round(length * 0.2, 2)), s.look("brick"))
    m = [f"M/{p}" for p in model("M")[1]]
    for age, (tint, letters) in AGES.items():
        parts = [f"{c}/Model" for c in letters] + [q.replace("M/", "M/Model/") for q in {"OldStone": m[:2], "OldTimber": m[2:] + ["M/roof"]}.get(age, [])]
        s.nodes.append(f'[node name="{age}" type="Node" parent="Ages" node_paths=PackedStringArray("Parts")]\nscript = ExtResource("tint")\nParts = [' + ", ".join(f'NodePath("../../Houses/House{q}")' for q in parts) + f']\nTint = Color({", ".join(map(str, tint))}, 1)\n')
    # Outer wall, cut down like a house when the view turns to look over it.
    # In lengths of 8 m, a buttress in each, so that the rest of it still closes the view.
    # Each is measured 5 m longer at both ends, so that it is cut too when it would stand at the side of the picture.
    for j in range(11):
        node = f"OuterWall{j}"; names.append(node)
        s.nodes.append(f'[node name="{node}" type="Node3D" parent="Houses" node_paths=PackedStringArray("Floors", "Lids")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, {8 * j - 33})\nscript = ExtResource("house")\nSize = Vector3(3, 18, 18)\nFloors = [NodePath("Low"), NodePath("Mid"), NodePath("High")]\nLids = [NodePath("Lid0"), NodePath("Lid1"), NodePath("Lid2")]\nTops = PackedFloat32Array(0.45, 5.2, 18)\n')
        for i, (n, part, low, top) in enumerate((("Low", "foot", 0, FOOT), ("Mid", "low", FOOT, 5.2), ("High", "high", 5.2, 18))):
            s.nodes.append(f'[node name="{n}" type="Node3D" parent="Houses/{node}"]\n')
            for k in range(2): s.piece(f"Part{k}", f"Houses/{node}/{n}", f"outer_wall_{'abac'[(2 * j + k) % 4]}_{part}", (0, 0, 5 + 4 * k), 0)
            # The stone inside it shows at the end of a length that stands beside a cut one.
            if i: s.mesh("Core", f"Houses/{node}/{n}", (2.9, round(top - low - (0.9 if i == 2 else 0), 2), 7.96), (1.5, round((top + low - (0.9 if i == 2 else 0)) / 2, 2), 9), plain)
            s.mesh(f"Lid{i}", f"Houses/{node}", (2.6, 0.04, 8), (1.5, top + 0.02, 9), s.look("room_floor"), extra="visible = false\n")
    # 1 the low stair, clear of the ground where its middle is worn, the king's road and the gate at its head.
    for node, scene, at in (("LowStair", "low_stair", (21, 0.05, 0)), ("KingsRoad", "kings_road", (0, 0, 0))):
        s.ext(scene, "PackedScene", ".tscn")
        s.nodes.append(f'[node name="{node}" parent="Edges" instance=ExtResource("{scene}")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {at[0]:g}, {at[1]:g}, {at[2]:g})\n')
    s.piece("FarGate", "Edges", "far_gate", GATE)
    # The road runs on under its houses. A cut one shows this low block with a dark top in its place.
    for n, x, z, w, d, *_ in road()[:len(ROAD)]:
        top = 2.8 if n[-1] in "CO" else 4.0
        s.mesh(f"Under_{n}", "Edges", (w - 0.3, top, d - 0.3), (x + w / 2, top / 2, z + d / 2), plain)
        s.mesh(f"UnderTop_{n}", "Edges", (w - 0.3, 0.04, d - 0.3), (x + w / 2, top + 0.02, z + d / 2), s.look("room_floor"))
    # The slit between house C and the first house of the road: a wall while both stand, and its foot always.
    names.append("SlitWall")
    s.nodes.append('[node name="SlitWall" type="Node3D" parent="Houses" node_paths=PackedStringArray("HeldBy")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 18.3, 10, 1.7)\nscript = ExtResource("house")\nHangs = true\nNeedsAll = true\nHeldBy = [NodePath("../HouseC"), NodePath("../Housewest_C")]\n')
    s.mesh("Mesh", "Houses/SlitWall", (2.2, 14, 0.9), (0, -3, 0), plain)
    s.mesh("SlitFoot", "Edges", (2.2, 0.44, 0.9), (18.3, 0.22, 1.7), plain)
    # Wider than the parapets by 0.3 m: beside them the ground dips, and the party would stick there on the way down.
    for n, x in (("West", 21.425), ("East", 24.575)): s.body(f"Parapet{n}", "Edges", (0.85, 4, 6.9), (x, 2, 3.45))
    # The ground swells by 0.125 m beside the lowest steps, and would show through the boards of a cut house.
    for n, x in (("West", 20.45), ("East", 25.55)): s.mesh(f"StairSwell{n}", "Edges", (1.06, 0.2, 3), (x, 0.1, 5.5), s.look("room_floor"))
    # 2 rail before the packed alley, 3 cart, 4 barred gate, 5 fallen stair, 6 rail and lower roofs.
    # The rope before the crowd at the Cleric's court, and its short side by the house.
    for k, (x, z, t) in enumerate(((38, 15.4, 0), (37.06, 14.42, 1))): s.piece(f"RopeRail{k}", "Edges", "edge_rope_rail", (x, 0, z), t)
    # The last length is cut short at the house.
    s.nodes.append('[node name="RopeRail2" type="MeshInstance3D" parent="Edges"]\ntransform = Transform3D(0.58, 0, 0, 0, 1, 0, 0, 0, 1, 39.45, 0, 15.42)\nmesh = ExtResource("edge_rope_rail")\n')
    s.piece("Cart", "Edges", "edge_cart", (39.95, 0, 22.5))
    s.piece("BarGate", "Edges", "edge_bar_gate", (6, 0, 28.1))
    # The landing hangs on house E and goes when that is cut. The rubble stays.
    s.piece("StairRubble", "Edges", "edge_fallen_stair_lower", (27, 0, 15), 1)
    names.append("StairLanding")
    s.nodes.append('[node name="StairLanding" type="Node3D" parent="Houses" node_paths=PackedStringArray("HeldBy")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 27, 2.4, 15)\nscript = ExtResource("house")\nHangs = true\nHeldBy = [NodePath("../HouseE")]\n')
    s.piece("Mesh", "Houses/StairLanding", "edge_fallen_stair_upper", (0, -2.4, 0), 1)
    # The steps down to the sewer lie in a pit of two by two tiles.
    for k in range(7):
        for i in range(2): s.piece(f"Step{k}_{i}", "Edges", ("kerb_a", "kerb_b")[(k + i) % 2], (33.5 + i, -0.24 * (k + 1), 34.15 + 0.28 * k))
        s.mesh(f"Tread{k}", "Edges", (2, 1, 0.3), (34, -0.24 * (k + 1) - 0.4, 34.1 + 0.28 * k), s.look("foot"))
    # The steps go under the street by a stone arch, the drain by a barred one. Behind it is a bank of earth, 0.42 m up.
    s.piece("SewerMouth", "Edges", "sewer_mouth", (32, 0, 36))
    for i, (n, x, z, t) in enumerate((("barrel_b", 38.2, 37.6, 0), ("barrel_a", 37.5, 38.1, 1), ("wood_stack", 33.4, 39.0, 0), ("ash_heap", 35.7, 38.6, 0))):
        s.piece(f"Bank{i}_{n}", "Edges", n, (x, 0.42, z), t)
    # Things that stand in the way.
    for n, x, z, w, d, h in THINGS:
        s.body(n + "Body", "Things", (w - 0.2, 2, d - 0.2), (x + w / 2, 1, z + d / 2))
    # quarter turns as degrees, the way piece() turns them.
    degrees = (0, -90, 180, 90, 45, 135)
    stands = [(n, x, z, t, size[0] if size else 1) for n, x, z, t, *size in PIECES if n not in WALKED_OVER] + [(n, x, z, t, 1) for n, x, y, z, t, _ in FRONTS if n == "ladder"]
    path = "res://assets/models/scenery/ward/%s.res"
    outlines = footprint.measure(sorted({path % q[0] for q in stands}))
    shapes, bodies = footprint.body([footprint.turned(o, x, z, degrees[t], size) for n, x, z, t, size in stands if footprint.wide(o := outlines[path % n]) >= SMALL], "Pieces", "Things")
    s.subs += shapes
    s.nodes += [b.replace(' groups=["furniture"]', "") for b in bodies]
    for k, (n, x, z, t, *size) in enumerate(PIECES): s.piece(f"Piece{k}_{n}", "Things", n, (x, 0, z), t, ' groups=["overhead_part"]' if n.startswith(("trestle", "post")) else "", *size)
    s.exts.append('[ext_resource type="PackedScene" path="res://scenes/props/ward_smoke.tscn" id="smoke"]\n')
    for k, (n, x, z, t) in enumerate(DIRT): s.piece(f"Dirt{k}_{n}", "Things", n, (x, 0, z), t)
    def hung(node, x, y, z, held):
        """A node that goes with its house when that is cut."""
        names.append(node)
        s.nodes.append(f'[node name="{node}" type="Node3D" parent="Houses" node_paths=PackedStringArray("HeldBy")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x:g}, {y:g}, {z:g})\nscript = ExtResource("house")\nHangs = true\nHeldBy = [NodePath("../House{held}")]\n')
        return "Houses/" + node
    def smoke(parent, x, y, z): s.nodes.append(f'[node name="Smoke" parent="{parent}" instance=ExtResource("smoke")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x:g}, {y:g}, {z:g})\n')
    for k, (x, z, t, held) in enumerate(VENTS):
        spot = hung(f"Vent{k}", x, 1, z, held)
        s.piece("Mesh", spot, "wall_vent", (0, 0, 0), t)
        smoke(spot, 0.1 if t == 3 else 0, 1.2, 0.1 if t == 0 else 0)
    for k, (n, x, y, z, t, held) in enumerate(FRONTS):
        # A cut house still stands to its foot, so what hangs at the ground is held a metre up.
        s.piece("Mesh", hung("ClerkSign" if n == "sign_seal" else f"Front{k}", x, max(y, 1), z, held), n, (0, y - max(y, 1), 0), t)
    # The tavern's thick pipe, which split_pipe.gd takes out of its first floor.
    s.piece("Mesh", hung("StairPipe", 21, 3, 9, "A"), "stair_pipe", (-10, -3, 0))
    for k, (x, y, z, held) in enumerate(SMOKE):
        if held: smoke(hung(f"Smoke{k}", x, y, z, held), 0, 0, 0)
        else:
            s.nodes.append(f'[node name="Smoke{k}" type="Node3D" parent="Things"]\n')
            smoke(f"Things/Smoke{k}", x, y, z)
    skin = s.res("ShaderMaterial", "scum", 'shader = ExtResource("scum")\nshader_parameter/skin = ExtResource("scum_skin")')
    s.nodes.append(f'[node name="DrainSkin" type="MeshInstance3D" parent="Things"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 37.5, -0.09, 33)\ncast_shadow = 0\nmesh = {s.res("PlaneMesh", "skin", f"material = {skin}{chr(10)}size = Vector2(3, 6)")}\n')
    for k in range(6): s.piece(f"Lip{k}", "Things", ("kerb_a", "kerb_b")[k % 2], (36.05, 0, 30.5 + k), 1)
    # Overhead, each its own node: the field fades one over the party, and HouseCutaway switches it off with a house that holds it.
    for k, (n, x, y, z, t, held, fades) in enumerate(OVERHEAD):
        node = f"Over{k}_{n}"; names.append(node)
        s.nodes.append(f'[node name="{node}" type="Node3D" parent="Houses" node_paths=PackedStringArray("HeldBy"){f' groups=["{"overhead_part" if "washing" in n else "overhead"}"]' if fades else ""}]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, {y}, {z})\nscript = ExtResource("house")\nHangs = true\nNeedsAll = {"true" if "bridge" in n else "false"}\nHeldBy = [{", ".join(f'NodePath("../House{h}")' for h in held)}]\n')
        s.piece("Mesh", f"Houses/{node}", n, (0, 0, 0), t)
    for k, (x, z, t) in enumerate(POSTS):
        s.piece(f"Lamp{k}", "Lamps", "street_lamp", (x, 0, z), t)
        s.nodes.append(f'[node name="Light" type="OmniLight3D" parent="Lamps/Lamp{k}"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0.54, 1.7, 0)\nlight_color = Color(1, 0.77, 0.52, 1)\nlight_energy = 12.0\nlight_specular = 0.15\n{LAMP_SHADOW}omni_range = 7.0\nomni_attenuation = 1.2\n')
    # The two lanterns on the ground between the Cleric and the Player's place, the brightest light of the court: the old one until their talk, then the one the Father mended.
    # The clips that swap them fit only these places, and show each lantern square to the camera.
    s.exts.append('[ext_resource type="Script" path="res://scripts/world/StepThing.cs" id="step_thing"]\n[ext_resource type="Script" path="res://scripts/world/DoorHours.cs" id="hours"]\n')
    for name, thing, x, z, when in (("cleric_lantern_old", "cleric_lantern", 35.15, 16.95, "Until"), ("lantern_mended", "mended_lantern", 35.29, 16.81, "From")):
        s.nodes.append(f'[node name="{thing}" type="Node3D" parent="Things"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, 0, {z})\n{"visible = false" + chr(10) if when == "From" else ""}script = ExtResource("step_thing")\nThingId = &"{thing}"\n{when} = "ward_3_cleric"\n')
        s.piece("Model", f"Things/{thing}", name, (0, 0, 0), 4)
    s.nodes.append('[node name="ClericLight" type="OmniLight3D" parent="Lamps"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 35.6, 0.75, 17.15)\nlight_color = Color(1, 0.72, 0.42, 1)\nlight_energy = 4.0\nlight_specular = 0.0\nlight_cull_mask = 4294967293\nomni_range = 5.5\nshadow_enabled = true\n')
    # The people are on render layer 2. Their share of the lantern is weak, or their shirts burn out.
    s.nodes.append('[node name="ClericGlow" type="OmniLight3D" parent="Lamps"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 35.6, 0.75, 17.15)\nlight_color = Color(1, 0.72, 0.42, 1)\nlight_energy = 0.5\nlight_specular = 0.0\nlight_cull_mask = 2\nomni_range = 4.0\n')
    # Black ground past the map, so that no pale empty land shows behind a cut house.
    dark = s.look("room_floor")
    # None lies east of the map: no view looks down there, and through the lane behind the cart it would show black in the haze.
    # It climbs away from the map by 9 degrees, since the land there swells.
    c, n = math.cos(math.radians(9)), math.sin(math.radians(9))
    for k, (turn, x0, z0, x1, z1) in enumerate((((1, 0, 0, 0, c, -n, 0, n, c), -30, -40, 17, 0), ((1, 0, 0, 0, 1, 0, 0, 0, 1), 11, 0, 17, 2))):
        # The edge nearest the map lies at 0.12 m.
        rise = 0.44 if k else 0.12 + n * (z1 - z0) / 2
        s.nodes.append(f'[node name="Dark{2 * k}" type="MeshInstance3D" parent="Edges"]\ntransform = Transform3D({", ".join(f"{v:.5g}" for v in turn)}, {(x0 + x1) / 2:g}, {rise:.4g}, {(z0 + z1) / 2:g})\ncast_shadow = 0\nmesh = {s.res("PlaneMesh", f"dark{k}", f"material = {dark}{chr(10)}size = Vector2({x1 - x0:g}, {z1 - z0:g})")}\n')
    # The same to the west and the south, for the turned views and past the lower roofs.
    for k, (turn, at, size) in enumerate((((c, n, 0, -n, c, 0, 0, 0, 1), (-21, 0.12 + 24 * n, 20), (48, 100)), ((1, 0, 0, 0, c, n, 0, -n, c), (16.85, 0.12 + 15 * n, 55), (29.7, 30)), ((1, 0, 0, 0, c, n, 0, -n, c), (48.15, 0.12 + 15 * n, 55), (23.7, 30)))):
        s.nodes.append(f'[node name="DarkSide{k}" type="MeshInstance3D" parent="Edges"]\ntransform = Transform3D({", ".join(f"{v:.5g}" for v in turn + at)})\ncast_shadow = 0\nmesh = {s.res("PlaneMesh", f"darkside{k}", f"material = {dark}{chr(10)}size = Vector2({size[0]:g}, {size[1]:g})")}\n')
    # The south street climbs from the bank between its houses.
    up = math.atan2(1.0, 17)
    # It wears the thin haze of the house at its end. That shader does not repeat its picture, so the ground lies in four lengths.
    paving = s.res("ShaderMaterial", "south_street", 'shader = ExtResource("far_haze")\nshader_parameter/atlas = ExtResource("cobbles")\nshader_parameter/reach = 23.0\nshader_parameter/haze = 0.45\nshader_parameter/tone = 0.8')
    s.nodes.append(f'[node name="SouthStreet" type="Node3D" parent="Edges"]\ntransform = Transform3D(1, 0, 0, 0, {math.cos(up):.5g}, {math.sin(up):.5g}, 0, {-math.sin(up):.5g}, {math.cos(up):.5g}, 34, 0.43, 40)\n')
    for k in range(4): s.nodes.append(f'[node name="Ground{k}" type="MeshInstance3D" parent="Edges/SouthStreet"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, {4.25 * k + 2.125:g})\ncast_shadow = 0\nmesh = {s.res("PlaneMesh", "south_ground", f"material = {paving}{chr(10)}size = Vector2(4.3, 4.25)")}\n')
    for k, (n, x, z, t) in enumerate(SOUTH_THINGS): s.piece(f"Piece{k}_{n}", "Edges/SouthStreet", n, (x, 0, z), t)
    # Upright beyond the city wall, where the sky would show over the dark ground beside a cut length. It has no back, so the camera sees through it from outside.
    night = s.res("StandardMaterial3D", "night", 'shading_mode = 0\nalbedo_color = Color(0.05, 0.05, 0.068, 1)\ndisable_fog = true')
    s.nodes.append(f'[node name="DarkWest" type="MeshInstance3D" parent="Edges"]\ntransform = Transform3D(0, 1, 0, -1, 0, 0, 0, 0, 1, -4, 8.5, 20)\ncast_shadow = 0\nmesh = {s.res("PlaneMesh", "darkwest", f"material = {night}{chr(10)}size = Vector2(17, 100)")}\n')
    # Darkness at the foot of the drop, where the walls of the houses below end.
    s.nodes.append(f'[node name="DropDark" type="MeshInstance3D" parent="Edges"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 36, -5.2, 48)\ncast_shadow = 0\nmesh = {s.res("PlaneMesh", "dropdark", f"material = {dark}{chr(10)}size = Vector2(28, 24)")}\n')
    # Lamps on the house fronts, where their makers put them. The map's own wall lantern gives way to one of them.
    lamps = {}
    for f in ("lamps_timber.json", "lamps_stone.json", "lamps_gate.json"): lamps.update(json.load(open(os.path.join(WARD, f), encoding="utf-8")))
    where = {f"house_{h[0].lower()}": h for h in HOUSES if h[0].isupper()} | {"low_stair": ("Stair", 21, 0), "kings_road": ("Road", 0, 0)}
    fixed = [(h[1] + q[0], h[2] + q[2]) for part, spots in lamps.items() if (h := where.get(part.split("_floor")[0])) for q in spots if q[1] < 4]
    for k, (x, z, t) in enumerate(WALL_LAMPS):
        if any((x - a) ** 2 + (z - b) ** 2 < 1.6 ** 2 for a, b in fixed):
            print("lantern left to the house at", x, z)
            continue
        # The lantern goes with its house when that is cut. Its light stays, as the light of every cut house does.
        back = next(h for h in HOUSES if h[1] - 0.05 <= x <= h[1] + h[3] + 0.05 and h[2] - 0.05 <= z <= h[2] + h[4] + 0.05)[0]
        node = f"Lantern{k}"; names.append(node)
        s.nodes.append(f'[node name="{node}" type="Node3D" parent="Houses" node_paths=PackedStringArray("HeldBy")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, 2.1, {z})\nscript = ExtResource("house")\nHangs = true\nHeldBy = [NodePath("../House{back if back.isupper() else "Fill" + back.upper()}")]\n')
        s.piece("Mesh", f"Houses/{node}", "wall_lantern", (0, 0, 0), t)
        s.nodes.append(f'[node name="WallLight{k}" type="OmniLight3D" parent="Lamps"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x + (0.4 if t == 3 else -0.4 if t == 1 else 0):g}, {1.75 if k == 9 else 1.95}, {z + (0.4 if t == 0 else 0):g})\nlight_color = Color(1, 0.77, 0.52, 1)\nlight_energy = {3.8 if k == 9 else 4.4}\nlight_specular = 0.15\n{SPARES_PEOPLE if k == 9 else ""}{lamp_shadow(f"WallLight{k}")}omni_range = 5.4\nomni_attenuation = {1.4 if k == 9 else 1.2}\n')
        # The food seller stands right under the stalls' lantern.
        if k == 9: s.nodes.append(f'[node name="WallLight9People" type="OmniLight3D" parent="Lamps"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x + (0.4 if t == 3 else -0.4 if t == 1 else 0):g}, 1.75, {z + (0.4 if t == 0 else 0):g})\nlight_color = Color(1, 0.77, 0.52, 1)\nlight_energy = 1.6\nlight_specular = 0.0\nlight_cull_mask = 2\nomni_range = 5.4\nomni_attenuation = 1.4\n')
    # The forge's lamp is its fire, and weaker.
    for part, spots in lamps.items():
        h = where.get(part.split("_floor")[0])
        if part == "house_m_floor_1": continue  # the same lamp as in floor_0
        for k, (x, y, z) in enumerate(spots if h else []):
            low = h[0] == "J"
            power, reach = (0.7, 3) if low else (2.0, 4.4) if h[0] == "Stair" else (2.4, 4.4) if h[0] == "Road" else (4.4, 5.4)
            s.nodes.append(f'[node name="House{h[0]}{part[-1]}_{k}" type="OmniLight3D" parent="Lamps"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {h[1] + x:g}, {y:g}, {h[2] + z:g})\nlight_color = Color(1, {0.5 if low else 0.77}, {0.2 if low else 0.52}, 1)\nlight_energy = {power}\nlight_specular = 0.15\n{"" if h[0] == "Road" or f"{h[0]}{part[-1]}_{k}" in PLAIN_LAMPS else lamp_shadow(f"House{h[0]}{part[-1]}_{k}")}omni_range = {reach}\n{"omni_attenuation = 1.2" + chr(10) if reach == 5.4 else ""}{SPARES_PEOPLE if (h[0], part[-1], k) == ("T", "0", 1) else ""}')
    # The last two are the fires in the bowls beside the gate.
    s.exts.append('[ext_resource type="Script" path="res://scripts/props/FlickerLight.cs" id="flicker"]\n')
    for k, (x, y, z) in enumerate(lamps["far_gate"]):
        fire = k >= len(lamps["far_gate"]) - 2
        s.nodes.append(f'[node name="FarGate{k}" type="OmniLight3D" parent="Lamps"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {GATE[0] + x:g}, {GATE[1] + y:g}, {GATE[2] + z:g})\nlight_color = Color(1, {0.68 if fire else 0.77}, {0.4 if fire else 0.52}, 1)\nlight_energy = {3.4 if fire else 2.6}\nlight_specular = 0.15\nomni_range = {6 if fire else 7}\n{FIRELIGHT if fire else ""}')
    # The tavern's own glow: three along the big window and one at the door, close to the wall. The middle one is the strongest and throws the shadows.
    for k, z in enumerate((4.6, 5.7, 6.8, 2.7)):
        s.nodes.append(f'[node name="Tavern{k}" type="OmniLight3D" parent="Lamps"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {22.1 if k == 1 else 21.35}, {1.3 if k == 1 else 1}, {9 + z:g})\nlight_color = Color(1, 0.75, 0.5, 1)\nlight_energy = {(0.8, 8.0, 0.8, 2.0)[k]}\n{LAMP_SHADOW if k == 1 else ""}omni_range = {7.0 if k == 1 else 5.0}\nomni_attenuation = 1.4\n')
    for n, x, y, z, reach, power, tint in GLOWS: s.nodes.append(f'[node name="Glow{n}" type="OmniLight3D" parent="Lamps"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, {y}, {z})\nlight_color = Color(1, {tint}, {0.62 if n.startswith("Window") else tint * 0.42:.2f}, 1)\nlight_energy = {power}\nlight_specular = 0.1\n{lamp_shadow(f"Glow{n}") if n in ("WashDoor", "WindowD", "WindowQ", "WindowZ") else ""}omni_range = {reach}\n{SPARES_PEOPLE if n == "WashRoom" else ""}')
    s.exts.append('[ext_resource type="PackedScene" path="res://scenes/world/ward_person.tscn" id="person"]\n')
    for who in sorted({p[1] for p in PEOPLE} | {"ward_carrier", "ward_porter", "ward_oven_woman"}): s.exts.append(f'[ext_resource type="Resource" path="res://assets/sprites/npcs/{who}/sprite.tres" id="who_{who}"]\n')
    s.exts.append('[ext_resource type="Script" path="res://scripts/world/PoseMark.cs" id="pose_mark"]\n')
    for i, (name, who, clip, x, z, way) in enumerate(PEOPLE):
        if name == "child":
            s.nodes.append(CHILD)
            continue
        s.nodes.append(f'[node name="{name}" parent="People" instance=ExtResource("person")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x:g}, 0, {z:g})\nPersonId = &"{name}"\nDefinition = ExtResource("who_{who}")\nIdleClip = &"{clip}"\nStartFrame = {i * 5 % 23}\n{f"ReachSize = Vector3({FAR[name][0]:g}, 1, {FAR[name][1]:g}){chr(10)}" if name in FAR else ""}{"Lift = 0.2" + chr(10) if clip == "lie" else "Lift = 0.84" + chr(10) if name == "raker" else ""}{"CueHeight = 1.15" + chr(10) if name == "cleric" else ""}{"TurnsToTalk = false" + chr(10) if clip in STAY_AT or name == "waiting4" else ""}Facing = Vector2({f"{way[0]}, {way[1]}" if isinstance(way, tuple) else f"{way}, 0"})\n')
    s.exts.append('[ext_resource type="Script" path="res://scripts/world/HandFit.cs" id="hand_fit"]\n[ext_resource type="Script" path="res://scripts/world/ClipPart.cs" id="clip_part"]\n')
    for name, who, clip, x, z, way in PEOPLE:
        if name not in WORKS: continue
        (px, py), (fx, fz) = WORKS[name], way if isinstance(way, tuple) else (way, 0)
        off = (px - 63.5) * 0.02 / math.hypot(fx, fz); lies = clip == "lie"
        s.nodes.append(f'[node name="Hands_{name}" type="Node3D" parent="People"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x + fx * off:g}, {(98 - py) * 0.02 + (0.17 if lies else 0):g}, {z + fz * off:g})\nscript = ExtResource("hand_fit")\nPersonId = &"{name}"\nClips = [&"{clip}"]\nPixel = Vector2i({px}, {py})\nSeconds = 0.01\n{"" if lies else "AcrossOnly = true" + chr(10)}')
    for node, part, who, x, y, z, turn, axis, deg in CLIP_PARTS:
        s.piece(node, "People", part, (x, y, z), turn)
        s.nodes[-1] += f'script = ExtResource("clip_part")\nPersonId = &"{who}"\nClip = &"{next(p[2] for p in PEOPLE if p[0] == who)}"\nDegrees = PackedFloat32Array({", ".join(map(str, deg))})\nAxis = Vector3{axis}\n'
    s.nodes.append(CARRIER)
    s.nodes.append(DOUGH)
    s.nodes.append(FRIEND)
    s.exts.append('[ext_resource type="Script" path="res://scripts/world/TalkMark.cs" id="talk_mark"]\n')
    for name, mark, x, z, (fx, fz) in TALK_MARKS: s.nodes.append(f'[node name="{name}" type="Marker3D" parent="Marks"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x:g}, 0, {z:g})\nscript = ExtResource("talk_mark")\nMarkId = &"{mark}"\nFacing = Vector2({fx}, {fz})\n')
    # Where the boys turn back. The camera looks up the king's road from over the street.
    s.exts.append('[ext_resource type="PackedScene" path="res://scenes/world/ward_turn_back.tscn" id="turn_back"]\n')
    down = math.radians(1)
    s.nodes.append(f'[node name="TurnBackView" type="Marker3D" parent="People"]\ntransform = Transform3D(1, 0, 0, 0, {math.cos(down):.5g}, {math.sin(down):.5g}, 0, {-math.sin(down):.5g}, {math.cos(down):.5g}, 22.75, 3.54, 9.752)\n')
    hides = ["ClerkSign", "StairPipe"] + [f"Over{k}_{o[0]}" for k, o in enumerate(OVERHEAD) if o[1] == 21 and not o[0].startswith("cable")]
    paths = lambda nodes: ", ".join(f'NodePath("../../Houses/{n}")' for n in nodes)
    s.nodes.append(f'[node name="turn_back" parent="People" node_paths=PackedStringArray("View", "Hides", "ShowsWhole") instance=ExtResource("turn_back")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 23, 1.4, 1.7)\nReachSize = Vector3(4, 1, 1)\nBackWay = Vector2(0, 1)\nView = NodePath("../TurnBackView")\nViewFov = 57.0\nViewSeconds = 1.8\nHides = [{paths(hides)}]\nShowsWhole = [{paths(("HouseO",))}]\n')
    s.nodes.append('[node name="forge_door" type="Node" parent="People"]\nscript = ExtResource("hours")\nExit = "B"\nShutsAfter = "ward_5b_mended"\n')
    s.exts.append('[ext_resource type="PackedScene" path="res://scenes/world/ward_thing.tscn" id="thing"]\n')
    for name, x, z, w, d in EXAMINED + TRIGGERS: s.nodes.append(f'[node name="{name}" parent="People" instance=ExtResource("thing")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x:g}, 0, {z:g})\nPersonId = &"{name}"\nReachSize = Vector3({w:g}, 1, {d:g})\n')
    # The sounds have a scene of their own, which this script never writes.
    s.exts.append('[ext_resource type="PackedScene" path="res://scenes/world/landmarks/w1_ward_sounds.tscn" id="sounds"]\n')
    s.nodes.append('[node name="Sounds" parent="." instance=ExtResource("sounds")]\n')
    for n, (x, z) in MARKS.items(): s.nodes.append(f'[node name="{n}" type="Marker3D" parent="Marks"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x}, 0, {z})\n')
    for x, z, w, d, n in SEEN:
        y, h = (2, 5) if n == "Street" else (1, 3)  # up to the head of the stair
        shape = s.res("BoxShape3D", f"{w}, {h}, {d}", f"size = Vector3({w}, {h}, {d})")
        s.nodes.append(f'[node name="{n}" type="Area3D" parent="Zones"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {x + w / 2:g}, {y}, {z + d / 2:g})\ncollision_layer = 0\ncollision_mask = 2\nmonitorable = false\n')
        s.nodes.append(f'[node name="Shape" type="CollisionShape3D" parent="Zones/{n}"]\nshape = {shape}\n')
        if n in REACH:
            # The second shape. HouseCutaway keeps only the first one's ground clear.
            rx, rz, rw, rd = REACH[n]
            shape = s.res("BoxShape3D", f"{rw}, {h}, {rd}", f"size = Vector3({rw}, {h}, {rd})")
            s.nodes.append(f'[node name="Reach" type="CollisionShape3D" parent="Zones/{n}"]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {rx + rw / 2 - x - w / 2:g}, 0, {rz + rd / 2 - z - d / 2:g})\nshape = {shape}\n')
    head = '''[gd_scene format=3]

; The lower ward as plain blocks, written by tools/art/lower_ward/blocks/build_blocks.py. Do not edit by hand.
; The origin is the map's north-west corner, 1 m a tile, +X east, +Z south.

[ext_resource type="Script" path="res://scripts/world/HouseCutaway.cs" id="cutaway"]
[ext_resource type="Script" path="res://scripts/world/CutHouse.cs" id="house"]
[ext_resource type="Script" path="res://scripts/world/HouseTint.cs" id="tint"]
[ext_resource type="Shader" path="res://assets/shaders/cut_room.gdshader" id="cut_room"]
[ext_resource type="Shader" path="res://assets/shaders/drain_scum.gdshader" id="scum"]
[ext_resource type="Shader" path="res://assets/shaders/ward_far_haze.gdshader" id="far_haze"]
[ext_resource type="Texture2D" path="res://assets/textures/terrain/ward/drain_scum.png" id="scum_skin"]
[ext_resource type="Texture2D" path="res://assets/textures/terrain/ward/cut_planks.png" id="planks"]
[ext_resource type="Texture2D" path="res://assets/models/scenery/ward/atlas_household.res" id="household_atlas"]
[ext_resource type="Texture2D" path="res://assets/textures/terrain/ward/fill_stone.png" id="fill_stone"]
[ext_resource type="Texture2D" path="res://assets/textures/terrain/ward/w1_reach.png" id="reach"]
[ext_resource type="Texture2D" path="res://assets/textures/terrain/ward/cobble_field.png" id="cobbles"]
[ext_resource type="Material" path="res://assets/models/scenery/ward/foot_shade.tres" id="foot_shade"]

'''
    root = '[node name="Ward" type="Node3D"]\n\n' + '[node name="Houses" type="Node3D" parent="." node_paths=PackedStringArray("Houses", "Zones")]\nscript = ExtResource("cutaway")\nHouses = [' + ", ".join(f'NodePath("{n}")' for n in names) + "]\nZones = [" + ", ".join(f'NodePath("../Zones/{z[4]}")' for z in SEEN) + "]\n"
    for n in ("Edges", "Things", "Lamps", "People", "Marks", "Zones", "Ages"): root += f'\n[node name="{n}" type="Node3D" parent="."]\n'
    return head + "".join(s.exts) + "\n" + "\n".join(s.subs) + "\n" + root + "\n" + "\n".join(spare_crowd(n) for n in s.nodes)


DRAFT = sys.argv[2] if sys.argv[1:2] == ["draft"] else ""
SCENE = landmark()
if not DRAFT: hooks.write(ROOT, PEOPLE, SCENE, EXAMINED)
for path, text in (("assets/world/screens/w1_ward.txt", picture()), ("scenes/world/landmarks/w1_ward.tscn", SCENE)):
    with open(os.path.join(DRAFT, os.path.basename(path)) if DRAFT else os.path.join(ROOT, path), "w", encoding="utf-8", newline="\n") as f: f.write(text)
    print("draft" if DRAFT else path, len(text))
