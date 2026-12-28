"""Write the rooms from the tables below: scenes/world/landmarks/loft_room.tscn, forge_room.tscn, home_room.tscn, laundry_room.tscn and chapel_room.tscn.
The maps' own landmark scenes, w4_loft.tscn, w3_forge.tscn, w5_neighbour.tscn and w6_washhouse.tscn, hold a room each, and the people and talks beside it. This script leaves those four alone.

    python tools/art/lower_ward/rooms/make_scenes.py [loft] [forge] [home] [laundry] [chapel]

Origin: the floor's inside north-west corner, 1 m a tile, +X east, +Z south, +Y up.
Each wall is one node, wall_n, wall_e, wall_s or wall_w, with everything that hangs on it. HouseCutaway, the ward's own script, hides the ones before the party.
A household item whose model does not exist yet leaves an empty Marker3D in its place.
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).parent
ROOT = HERE.parents[3]
sys.path.insert(0, str(ROOT / "tools/world"))
import footprint

WARD = ROOT / "assets/models/scenery/ward"
N, W, E, S, T = "wall_n", "wall_w", "wall_e", "wall_s", "Things"
# What is left of the day outside, through a window or a door.
DUSK = (0.66, 0.75, 0.92)
# model, parent, position, turn in degrees, lean back in degrees
LOFT = {
    "root": "Loft",
    "size": (6, 5),
    "ambient": (0.46, 0.51, 0.66, 0.6),
    # Fades while it hides someone: see "overhead_part" in CODE_HOWTO.md.
    "overhead": ["Line"],
    "holes": [(5, 3)],
    # Solid parts of the walls and the roof, x and z from and to: the chimney and two posts.
    "frame": [(1.76, 0, 2.74, 0.7), (2.66, 0.83, 2.82, 0.99), (4.82, 0.83, 4.98, 0.99)],
    "not_on_people": ["SkylightBeam", "WindowBeam"],
    "only_on_things": ["HatchLamp"], "only_on_people": ["HatchLampPeople"], "flicker": {"HatchLamp": 0.07, "HatchLampPeople": 0.07},
    # Tiles (x, z) that nothing stands on: one tile wide from the hatch to the window, the wash things and the bed, and round the table.
    "clear": [(4, 3), (3, 3), (2, 3), (1, 3), (1, 2), (1, 1), (2, 1), (3, 1), (4, 1), (4, 2)],
    "marks": {"HatchMark": ((4.5, 0, 3.5), 0), "BedMark": ((1.4, 0, 1.45), 0), "WindowMark": ((1.4, 0, 3.4), 0)},
    "routes": [("hatch to bed", (4.4, 3.5), (1.5, 1.6)), ("hatch to window", (4.4, 3.5), (1.5, 3.5)), ("hatch to bucket", (4.4, 3.5), (3.6, 1.6))],
    "things": [
        ("loft_floor", ".", (0, 0, 0)), ("loft_ladder", ".", (0, 0, 0)), ("loft_north", N, (0, 0, 0)), ("loft_west", W, (0, 0, 0)), ("loft_east", E, (0, 0, 0)),
        ("loft_view", W, (-0.13, 1.08, 3.35), 90), ("loft_ties", N, (0, 0, 0)),
        ("loft_bed", T, (0.88, 0, 0.56), 90), ("loft_box", T, (0.38, 0, 1.52), 90), ("leak_bucket", T, (3.95, 0, 0.5)), ("loft_hatch_lid", E, (5.8, 0, 3.5), -90),
        # The middle: table, stool and the washing over them.
        ("loft_table", T, (2.5, 0, 2.5), 5), ("loft_stool", T, (3.3, 0, 2.5), 40), ("loft_cord", "Line", (0, 0, 2.72)),
        # The tavern's stores.
        ("barrel", T, (5.68, 0, 0.45), 20), ("barrel", T, (5.14, 0, 0.36), 50), ("barrel", T, (5.62, 0, 1.1), 80), ("barrel", T, (5.6, 0.62, 1.12), 10),
        ("crate_c", T, (5.66, 0, 1.86), -90), ("crate_a", T, (5.6, 0, 2.6), -86), ("crate_b", T, (5.66, 0.42, 2.58), -70), ("crate_b", T, (5.7, 0.36, 1.7), -98),
        # West wall and the front.
        ("crate_a", T, (0.36, 0, 3.35), 90), ("loft_planks", W, (0.0, 0, 2.5), 90), ("crate_a", T, (0.42, 0, 4.6), 4), ("crate_b", T, (0.44, 0.42, 4.6), -12), ("barrel", T, (1.0, 0, 4.62), 30),
        ("loft_boards", T, (2.95, 0, 4.72), 1.5), ("crate_b", T, (2.35, 0.17, 4.7), 12), ("crate_c", T, (4.6, 0, 4.7), -3), ("crate_a", T, (3.62, 0.18, 4.72), 5), ("crate_b", T, (0.98, 0.62, 4.66), 24), ("crate_b", T, (5.2, 0, 4.72), 8),
    ],
    # item, place, parent, position, turn, lean
    "items": [
        ("clothes_cord", "Washing", "Line", (3.3, 1.92, 2.72)), ("pegs_clothes", "Pegs", W, (0.0, 1.5, 2.48), 90), ("shelf_jars", "Shelf", W, (0.0, 1.4, 1.62), 90),
        ("washbasin", "Basin", T, (0.36, 0.42, 3.3), 90), ("boots", "Boots", T, (0.85, 0, 1.24), 160), ("rug", "Rug", T, (1.52, 0.0, 1.45), 4),
        ("bowl_set", "Bowl", T, (2.42, 0.42, 2.52), 20), ("candle_stub", "Candle", T, (0.36, 0.37, 1.72), 0), ("game_board", "Game", T, (2.76, 0.42, 2.46), 14),
        ("onion_string", "Onions1", N, (1.2, 1.98, 0.98), 0), ("herb_bundle_a", "Herbs1", N, (0.5, 1.98, 0.98), 0), ("herb_bundle_b", "Herbs2", N, (3.5, 1.98, 0.98), 90), ("onion_string", "Onions2", N, (5.3, 1.98, 0.98), 40),
        ("patched_curtain", "Curtain", N, (1.72, 1.62, 0.8), 90), ("drip_pot", "DripPot", T, (3.4, 0, 0.32), 20),
        ("basket_a", "Basket1", T, (5.6, 1.24, 1.14), 20), ("basket_b", "Basket2", T, (4.6, 0.36, 4.68), 0), ("blanket_folded", "Blanket", T, (5.72, 0.36, 2.02), -90),
        ("carved_toy", "Toy", T, (0.3, 0.37, 1.32), 60), ("sewing_box", "Sewing", T, (5.62, 0.74, 2.58), -70),
        ("bedroll", "Bedroll", T, (2.22, 0, 0.86), 0), ("height_notches", "Notches", N, (2.74, 0, 0.976), 0),
        ("rope_coil", "Rope", E, (6.0, 1.45, 4.5), -90), ("broom", "Broom", E, (5.78, 0, 2.94), -90, 9), ("sack_a", "Sack1", T, (5.68, 0, 4.62), -30), ("sack_a", "Sack2", T, (1.62, 0, 4.66), 15),
        ("sack_a", "Sack3", T, (4.68, 0, 0.42), 200), ("story/bottle", "Bottle1", W, (0.06, 0.72, 3.7), 0), ("story/bottle", "Bottle2", T, (5.14, 0.62, 0.36), 0), ("kettle", "Kettle", T, (0.98, 0.94, 4.66), 60),
        ("blanket_folded", "Blanket2", T, (2.94, 0.18, 4.72), 4), ("blanket_folded", "Blanket3", T, (2.92, 0.32, 4.71), -6), ("blanket_folded", "Blanket4", T, (2.95, 0.46, 4.73), 10), ("basket_a", "Basket3", T, (3.62, 0.6, 4.72), 30),
    ],
    "scenes": [("bucket_drip", "Drip", N, (3.95, 1.325, 0.52))],
    # name, parent, place, colour, energy, range, shadow, then for a spot: aim, angle
    "lights": [
        ("SkylightBeam", ".", (3.27, 1.42, 0.62), DUSK, 14, 6.0, True, (2.9, 0, 2.6), 54), ("SkylightGlow", ".", (3.27, 1.4, 1.2), DUSK, 1.1, 5.5, False),
        ("WindowBeam", ".", (-0.7, 1.75, 3.45), DUSK, 18, 5, True, (2.0, 0, 3.0), 34), ("WindowGlow", ".", (0.45, 1.35, 2.9), DUSK, 1.0, 3.8, False),
        ("HatchLamp", ".", (5.45, -0.3, 3.6), (1, 0.70, 0.42), 5.0, 4.2, True), ("HatchLampPeople", ".", (5.45, -0.3, 3.6), (1, 0.70, 0.42), 1.6, 4.2, False),
    ],
    # Every solid lies inside the tiles it blocks.
    "solids": [((0.88, 0.35, 0.5), (1.6, 0.7, 0.98)), ((2.25, 0.8, 0.35), (0.98, 1.6, 0.7)), ((0.45, 0.3, 1.5), (0.9, 0.6, 0.98)), ((3.7, 0.2, 0.4), (1.2, 0.4, 0.6)), ((2.74, 0.8, 0.91), (0.15, 1.6, 0.15)), ((4.9, 0.8, 0.91), (0.15, 1.6, 0.15)),
               ((5.2, 0.4, 0.45), (1.55, 0.8, 0.9)), ((5.65, 0.4, 1.95), (0.7, 0.8, 2.0)), ((2.5, 0.2, 2.5), (0.96, 0.42, 0.62)), ((3.3, 0.15, 2.5), (0.36, 0.3, 0.36)),
               ((0.2, 0.4, 2.5), (0.4, 0.8, 0.8)), ((0.33, 0.3, 3.35), (0.6, 0.6, 0.7)), ((0.95, 0.3, 4.64), (1.85, 0.6, 0.65)), ((2.95, 0.1, 4.72), (2.0, 0.4, 0.5)), ((4.6, 0.2, 4.7), (0.95, 0.4, 0.5)), ((5.55, 0.3, 4.6), (0.8, 0.6, 0.7))],
}
FORGE = {
    "root": "Forge",
    "size": (8, 7),
    # Two posts.
    "frame": [(3.28, 0.48, 3.52, 0.74), (5.18, 0.48, 5.42, 0.74)],
    "ambient": (0.46, 0.49, 0.62, 0.52),
    "only_on_things": ["Fire", "DoorLamp"], "only_on_people": ["FirePeople", "DoorLampPeople"], "falloff": {"Fire": 1.4, "NorthLamp": 1.4, "DoorLamp": 1.4},
    "flicker": {"Fire": 0.2, "FirePeople": 0.2, "NorthLamp": 0.06, "DoorLamp": 0.06, "DoorLampPeople": 0.06, "BenchLamp": 0.06, "NotesCandle": 0.1},
    # Tiles (x, z) that nothing stands on: the two-wide walk from the door to the strongbox, and round to the bench.
    "clear": [(x, z) for x in (5, 6) for z in range(1, 7)] + [(3, 4), (4, 4), (3, 5), (4, 5), (4, 6), (2, 5), (1, 5), (1, 4), (1, 3), (3, 3), (3, 2)],
    # The story's marks. Father and Friend walk straight between marks and steer round nothing.
    # A mark's -Z points the way that person faces: the Father west at both of his, the Friend east, the Player west at the talk and north to the strongbox.
    "marks": {"FatherAnvilMark": ((3.2, 0, 2.6), 90), "FatherBenchMark": ((3.42, 0, 4.65), 90), "FriendMark": ((1.5, 0, 5.3), -90), "PlayerTalkMark": ((4.5, 0, 4.5), 90), "DoorMark": ((5.5, 0, 6.5), 0), "StrongboxMark": ((6.0, 0, 1.0), 0)},
    "routes": [("door to strongbox", (5.99, 5.95), (6.0, 1.4)), ("door to the Father's back", (5.9, 5.9), (4.4, 4.6))],
    "lines": [("Friend, door to his mark", (5.5, 6.5), (1.5, 5.3)), ("Father, anvil to bench", (3.2, 2.6), (3.42, 4.65))],
    "things": [
        ("forge_floor", ".", (0, 0, 0)), ("forge_ground", ".", (0, 0, 0)), ("forge_step", ".", (5.5, 0, 7.0)), ("forge_north", N, (0, 0, 0)), ("forge_west", W, (0, 0, 0)), ("forge_east", E, (0, 0, 0)),
        # The door stands alone: move this row, the step above it and DoorMark.
        ("forge_door", S, (5.5, 0, 7.02), 180),
        ("small_forge", T, (0, 0, 2.0), 90), ("forge_hood", W, (0, 0, 2.0), 90), ("bellows", T, (1.45, 0, 0.72), -140), ("coal_bin", T, (0.52, 0, 0.03)), ("anvil", T, (2.82, 0, 2.88), -54), ("forge_bench", T, (2.67, 0, 4.13)),
        ("quench_tub", T, (0.42, 0, 3.35)), ("tool_rack", N, (2.5, 0, 0.02)), ("notes_table", T, (0.36, 0, 6.42), 90), ("loft_stool", T, (0.86, 0, 6.05), 30),
        ("crate_a", T, (2.5, 0, 0.36), -4), ("crate_b", T, (2.52, 0.42, 0.36), 14), ("horseshoe_heap", T, (4.72, 0, 0.28), 3), ("barrel", T, (3.06, 0, 0.36), 40),
        ("handcart", T, (3.88, 0, 1.6), 3), ("grindstone", T, (4.45, 0, 3.3), -20),
        ("wall_peg", N, (1.7, 1.24, 0.1)), ("wall_peg", W, (0.02, 1.98, 4.75), 90), ("wall_peg", W, (0.06, 1.86, 5.42), 90), ("wall_peg", E, (7.98, 1.8, 3.95), -90), ("crate_a", T, (4.5, 0, 2.48), 6),
        ("strongbox", T, (6.0, 0, 0.32)),
        # The key to it, in a hole in the brick, and the brick before the hole: see loose_brick.gd. Nothing stands or hangs between them and the camera of the strongbox scene.
        ("loose_brick", N, (6.621, 0.93, 0.0)), ("hidden_key", N, (6.605, 0.878, -0.045), 24),
        ("wall_lamp", N, (5.86, 1.95, 0.76)), ("lantern", T, (7.5, 0.72, 6.18), 30), ("wall_lamp", N, (2.2, 1.95, 0.62)),
        ("crate_a", T, (7.62, 0, 0.45), -90), ("crate_b", T, (7.64, 0.42, 0.42), -80), ("barrel", T, (7.36, 0, 1.72), 15), ("forge_shelves", E, (7.98, 0, 2.3), -90),
        ("crate_c", T, (7.36, 0, 2.6), -92), ("barrel", T, (7.32, 0, 3.55), 60), ("crate_a", T, (7.4, 0, 4.4), -84), ("crate_b", T, (7.4, 0.42, 4.42), -100),
        ("iron_bars", E, (8.0, 1.42, 5.15), -90), ("iron_scrap", E, (7.98, 0, 5.1), -90), ("iron_plates", E, (7.98, 0, 5.7), -90),
        ("crate_c", T, (7.55, 0, 6.3), -88), ("crate_b", T, (7.6, 0.36, 6.2), -70), ("barrel", T, (7.28, 0, 5.4), 0),
        ("crate_a", T, (1.4, 0, 6.66), 3), ("crate_b", T, (1.42, 0.42, 6.68), -14), ("crate_c", T, (2.3, 0, 6.7), 2), ("iron_scrap", W, (0.02, 0, 4.65), 90), ("low_rack", T, (3.48, 0, 6.72), -4),
    ],
    "items": [
        # On the beam's hooks. None hangs before the loose brick.
        ("mending_pot_e", "Mend1", N, (0.75, 1.96, 0.61), 70), ("mending_pot_c", "Mend2", N, (1.35, 1.96, 0.61), 20), ("chain_a", "Chain1", N, (3.08, 1.96, 0.61)), ("mending_pot_a", "Mend3", N, (2.55, 1.96, 0.61), 30), ("chain_b", "Chain2", N, (4.15, 1.96, 0.61), 20),
        ("mending_pot_d", "Mend4", N, (4.5, 1.96, 0.61), 140), ("mending_pot_b", "Mend5", N, (7.65, 1.96, 0.61), 35), ("mending_pot_c", "Mend6", N, (5.9, 1.96, 0.61), 200), ("chain_a", "Chain3", N, (6.4, 1.96, 0.61), 40),
        # On pegs.
        ("pegs_apron", "Apron", N, (1.7, 1.24, 0.1)), ("hoops", "Hoops", W, (0.02, 1.98, 4.75), 90), ("harness", "Harness", W, (0.06, 1.86, 5.42), 90), ("rope_coil", "Rope", E, (7.98, 1.6, 6.3), -90), ("hoops", "Hoops2", E, (7.98, 1.8, 3.95), -90),
        ("wall_shelf", "NotesShelf", W, (0.0, 1.3, 6.42), 90), ("shelf_goods_c", "NotesGoods", W, (0.1, 1.24, 6.42), 90),
        # West: fuel and water.
        ("ladle_bucket", "Ladle", T, (0.8, 0, 3.7), 30), ("coal_sack_a", "Coal1", T, (0.3, 0, 3.86), 80), ("coal_sack_b", "Coal2", T, (0.66, 0, 4.2), 20), ("wood_stack", "Wood", T, (0.42, 0, 5.3), 90), ("broom", "Broom", W, (0.2, 0, 5.85), 90, 9), ("pot_a", "HearthPot", T, (0.86, 0.66, 1.24), 40),
        # North.
        ("coal_sack_a", "Coal3", T, (1.97, 0, 0.3), -10), ("coal_sack_b", "Coal4", T, (3.85, 0, 0.32), -20), ("tool_roll", "Rolls", T, (2.52, 0.74, 0.36), 25), ("story/bottle", "Bottle", T, (3.06, 0.62, 0.36)), ("pan", "PanCrate", T, (7.64, 0.74, 0.42), 60),
        ("kettle", "CartKettle", T, (4.2, 0.5, 1.58), 70), ("pot_b", "CratePot", T, (4.42, 0.42, 2.5), 30), ("mug_b", "CrateMug", T, (4.66, 0.42, 2.38), 0),
        # East.
        ("shelf_goods_a", "Shelf1", E, (7.82, 1.3, 1.98), -90), ("shelf_goods_b", "Shelf2", E, (7.82, 0.86, 2.62), -90), ("shelf_goods_c", "Shelf3", E, (7.82, 0.42, 1.98), -90), ("basket_a", "Shelf4", E, (7.82, 0.86, 1.86), -90), ("sewing_box", "Shelf5", E, (7.82, 1.3, 2.72), -90), ("pot_a", "Shelf6", E, (7.82, 0.42, 2.75), -60),
        ("sack_b", "Sack1", T, (7.5, 0, 1.03), -40), ("rag_heap", "Rags", T, (7.36, 0, 2.6), -92), ("cart_wheel", "Wheel", E, (7.86, 0, 3.55), -90), ("jar_b", "BarrelJar", T, (7.3, 0.62, 3.5)), ("jar_a", "BarrelJar2", T, (7.4, 0.62, 3.64), 50),
        ("pot_b", "FloorPot", T, (7.2, 0, 3.94), -50), ("bread_board", "Bread", T, (7.4, 0.74, 4.42), -80), ("coal_sack_a", "Coal5", T, (7.32, 0, 4.93), -70), ("mug_a", "BarrelMug", T, (7.22, 0.62, 5.36), 120),
        # South.
        ("meal", "Meal", T, (0.32, 0.52, 6.72), 90), ("candle", "Candle", T, (0.24, 0.52, 6.05)), ("paper_rolls", "Papers", T, (0.16, 0.52, 6.36), 90), ("basket_b", "SouthBasket", T, (1.42, 0.74, 6.68), 20), ("coal_sack_b", "Coal6", T, (1.95, 0, 6.32), 10), ("sack_a", "Sack2", T, (1.24, 0, 6.26), 30), ("blanket_folded", "Sacking", T, (2.36, 0.34, 6.72), 8),
        ("pot_b", "SouthPot", T, (2.86, 0, 6.42), 70), ("chain_b", "RackChain", T, (3.483, 0.79, 6.772)), ("chain_a", "RackChain2", T, (3.78, 0.79, 6.79)),
        # Far from the loose brick: beside it the row of nails looked like a rack of keys in the strongbox scene.
        ("nail_board", "Nails", W, (0.0, 1.3, 5.55), 90),
        # On the bench and the board under it.
        ("file_tray", "Files", T, (2.54, 0.57, 4.85)), ("tool_roll", "BenchRoll", T, (2.67, 0.18, 3.8), 80), ("pan", "BenchPan", T, (2.64, 0.18, 4.4), 100),
    ],
    "ground_rise": 3,
    "lights": [
        ("Fire", ".", (1.05, 0.95, 2.0), (1, 0.62, 0.34), 9.0, 8.0, True), ("FirePeople", ".", (1.05, 0.95, 2.0), (1, 0.62, 0.34), 3.4, 7.0, False), ("NorthLamp", ".", (5.86, 1.45, 0.95), (1, 0.82, 0.64), 2.6, 5.5, True), ("DoorLamp", ".", (7.2, 1.15, 6.05), (1, 0.82, 0.64), 3.2, 5.5, True), ("DoorLampPeople", ".", (7.2, 1.15, 6.05), (1, 0.82, 0.64), 1.3, 5.5, False),
        ("BenchLamp", ".", (2.2, 1.45, 0.95), (1, 0.79, 0.57), 2.2, 4.0, False), ("NotesCandle", ".", (0.85, 1.2, 5.95), (1, 0.79, 0.58), 2.2, 4.0, False),
        # The hung lantern on the strongbox.
        ("BoxBeam", ".", (5.86, 1.5, 1.15), (1, 0.89, 0.77), 3, 2.6, False, (6.0, 0.35, 0.32), 24),
    ],
    # Every solid lies inside the tiles it blocks.
    "solids": [((0.5, 0.5, 2.0), (1.0, 1.0, 1.75)), ((1.45, 0.3, 0.6), (1.0, 0.7, 0.8)), ((0.5, 0.2, 0.34), (1.0, 0.5, 0.68)), ((2.7, 0.3, 2.86), (0.58, 0.6, 0.5)), ((2.67, 0.3, 4.13), (0.66, 0.6, 1.73)),
               ((0.45, 0.25, 3.5), (0.9, 0.5, 0.9)), ((0.45, 0.4, 4.9), (0.9, 0.8, 1.9)), ((0.45, 0.3, 6.45), (0.9, 0.6, 1.0)), ((1.97, 0.3, 6.5), (1.94, 0.8, 0.96)), ((4.5, 0.25, 2.48), (0.68, 0.5, 0.56)), ((1.97, 0.25, 0.3), (0.46, 0.5, 0.42)), ((3.8, 0.25, 0.32), (0.36, 0.5, 0.5)), ((3.49, 0.45, 6.72), (0.98, 0.9, 0.5)),
               ((2.5, 0.4, 0.36), (0.75, 0.8, 0.6)), ((4.72, 0.15, 0.28), (0.72, 0.3, 0.52)), ((3.06, 0.3, 0.36), (0.5, 0.62, 0.5)), ((3.4, 0.8, 0.61), (0.24, 1.6, 0.26)), ((5.3, 0.8, 0.61), (0.24, 1.6, 0.26)), ((6.0, 0.3, 0.3), (0.75, 0.6, 0.52)),
               ((4.05, 0.4, 1.63), (1.75, 0.8, 1.08)), ((4.45, 0.4, 3.3), (0.85, 0.8, 0.6)), ((7.5, 0.6, 3.5), (0.98, 1.2, 7.0))],
}


# The neighbour's one room, on the ground floor of house G.
HOME = {
    "root": "Home",
    "size": (5, 4),
    # The hearth.
    "frame": [(3.0, 0, 4.2, 0.8)],
    "ambient": (0.46, 0.52, 0.66, 0.8),
    "overhead": ["Line"],
    "only_on_things": ["Lamp", "TableCandle"], "only_on_people": ["LampPeople", "TableCandlePeople"], "falloff": {"Lamp": 1.5, "TableCandle": 1.3},
    "flicker": {"Lamp": 0.06, "LampPeople": 0.06, "TableCandle": 0.1, "TableCandlePeople": 0.1},
    # One tile wide from the door to the hearth, and the tile before the wash things.
    "clear": [(2, 3), (2, 2), (2, 1), (3, 1), (1, 2)],
    # spot_a faces the hearth, spot_b the table.
    "marks": {"DoorMark": ((2.5, 0, 3.5), 0), "spot_a": ((3.5, 0, 1.5), 0), "spot_b": ((2.5, 0, 2.5), -90)},
    "routes": [("door to spot_a", (2.5, 3.4), (3.5, 1.5)), ("door to spot_b", (2.5, 3.4), (2.5, 2.5))],
    "things": [
        ("home_floor", ".", (0, 0, 0)), ("home_step", ".", (2.5, 0, 4.0)), ("home_north", N, (0, 0, 0)), ("home_west", W, (0, 0, 0)), ("home_east", E, (0, 0, 0)), ("home_south", S, (0, 0, 0)),
        ("home_bed", T, (0.86, 0, 0.9), 90), ("home_chain", T, (2.3, 2.02, 3.25)), ("wall_lamp", T, (2.3, 2.02, 3.25)), ("home_cord", "Line", (0, 0, 2.6)), ("wall_shelf", N, (2.38, 1.32, 0.0)),
        # The table and what they sit on.
        ("home_table", T, (4.12, 0, 2.8), 2), ("home_bench", T, (4.72, 0, 2.8), -1), ("loft_stool", T, (3.42, 0, 2.5), 20), ("crate_b", T, (3.42, 0, 3.12), 84), ("crate_b", T, (4.1, 0, 3.66), 5),
        # Wash things and water in the east, stores in the west.
        ("crate_b", T, (4.7, 0, 1.5), -88), ("leak_bucket", T, (4.55, 0, 0.35)), ("crate_a", T, (0.33, 0, 2.98), 90), ("crate_c", T, (1.46, 0, 3.72), 2), ("crate_b", T, (0.76, 0, 3.72), -5), ("home_drying", N, (3.6, 1.56, 0.44)), ("home_coal", T, (4.0, 0.03, 0.68), 20),
    ],
    "items": [
        ("patched_curtain", "Curtain", T, (1.66, 1.68, 0.5), 90), ("blanket_folded", "Blanket", T, (0.6, 0.3, 1.25), 80), ("chamber_pot", "ChamberPot", T, (0.3, 0, 1.95), 24),
        ("clothes_cord", "Washing", "Line", (0.15, 1.9, 2.6)), ("pegs_clothes", "Pegs", W, (0.0, 1.5, 3.2), 90),
        # The shelf, the pole over it, and the floor by the hearth.
        ("jar_a", "Jar1", N, (2.12, 1.32, 0.09)), ("jar_b", "Jar2", N, (2.3, 1.32, 0.09), 40), ("jar_c", "Jar3", N, (2.46, 1.32, 0.09), 10), ("bowl_a", "ShelfBowl", N, (2.66, 1.32, 0.09)),
        ("onion_string", "Onions", N, (2.12, 2.0, 0.19)), ("herb_bundle_a", "Herbs1", N, (2.44, 2.0, 0.19)), ("herb_bundle_b", "Herbs2", N, (2.74, 2.0, 0.19), 50),
        ("wood_stack", "Wood", T, (2.66, 0, 0.22), 0), ("basket_b", "Basket1", T, (2.06, 0, 0.26), 12), ("pot_b", "Pot", T, (3.6, 0.055, 0.25), 20), ("mug_b", "MantelMug", N, (3.18, 0.78, 0.49)), ("jar_b", "MantelJar", N, (4.0, 0.78, 0.49)),
        # On the table.
        ("bowl_set", "Bowls", T, (4.1, 0.455, 2.52), 70), ("bread_board", "Bread", T, (4.14, 0.455, 2.86), 100), ("candle", "Candle", T, (4.02, 0.455, 3.14)), ("mug_a", "Mug1", T, (3.92, 0.455, 2.72), 120), ("mug_b", "Mug2", T, (4.3, 0.455, 3.12), 20), ("bowl_a", "Bowl1", T, (4.3, 0.455, 2.72)),
        # Wash things.
        ("washbasin", "Basin", T, (4.7, 0.32, 1.48), -90), ("drip_pot", "WashPot", T, (4.74, 0, 1.08), 30), ("shelf_jars", "Shelf", E, (5.0, 1.36, 1.5), -90), ("broom", "Broom", E, (4.82, 0, 2.08), -90, 9),
        # West and south: bedding, food, mending.
        ("blanket_folded", "Blanket2", T, (0.33, 0.42, 3.1), 86), ("blanket_folded", "Blanket3", T, (0.34, 0.562, 3.1), 94), ("basket_a", "Basket2", T, (0.33, 0.42, 2.78), 70), ("sack_b", "Sack", T, (0.29, 0, 3.66), 20), ("sack_a", "Sack2", T, (4.72, 0, 3.7), -30),
        ("rag_heap", "Mending", T, (1.46, 0, 3.72), 2), ("sewing_box", "Sewing", T, (0.76, 0.32, 3.72), -10), ("rug", "Rug", T, (1.2, 0, 2.34), 3), ("carved_toy", "Toy", T, (0.84, 0.044, 2.34), 35),
        ("mushroom_tray", "Mushrooms", T, (3.2, 0.03, 0.72), 0), ("candle_wax", "Wax", T, (4.02, 0.455, 3.14), 0),
    ],
    # The hung lamp and the candle on the table. Glow is the lamp's light come back off the walls.
    "lights": [
        ("Lamp", ".", (2.3, 1.5, 3.25), (1, 0.79, 0.57), 2.2, 6.5, True), ("LampPeople", ".", (2.3, 1.5, 3.25), (1, 0.79, 0.57), 0.3, 6.5, False), ("Glow", ".", (2.6, 1.75, 1.9), (1, 0.82, 0.64), 0.6, 4.8, False),
        ("TableCandle", ".", (4.02, 1.0, 3.14), (1, 0.74, 0.48), 6.5, 4.4, True), ("TableCandlePeople", ".", (4.02, 1.0, 3.14), (1, 0.74, 0.48), 0.6, 4.4, False),
    ],
    "solids": [((0.86, 0.4, 0.9), (1.66, 0.8, 1.66)), ((2.36, 0.25, 0.22), (1.1, 0.5, 0.42)), ((3.6, 0.8, 0.4), (1.2, 1.6, 0.8)), ((4.55, 0.12, 0.35), (0.34, 0.26, 0.34)), ((4.72, 0.25, 1.38), (0.48, 0.5, 0.75)), ((4.85, 0.5, 2.08), (0.26, 1.0, 0.26)),
               ((4.12, 0.25, 2.8), (0.64, 0.5, 1.04)), ((4.72, 0.15, 2.8), (0.3, 0.3, 0.98)), ((3.42, 0.16, 2.5), (0.38, 0.32, 0.38)), ((3.42, 0.16, 3.12), (0.44, 0.32, 0.5)), ((4.1, 0.16, 3.66), (0.5, 0.32, 0.44)),
               ((4.72, 0.25, 3.7), (0.46, 0.5, 0.46)), ((0.3, 0.1, 1.95), (0.26, 0.2, 0.26)), ((0.33, 0.3, 2.98), (0.52, 0.7, 0.66)), ((0.29, 0.2, 3.66), (0.5, 0.42, 0.46)), ((0.76, 0.25, 3.72), (0.48, 0.5, 0.42)), ((1.46, 0.2, 3.72), (0.95, 0.42, 0.5)), ((0.84, 0.1, 2.34), (0.2, 0.18, 0.16))],
}


# The washhouse, on the ground floor of house T. Its floor is 6.4 by 3.6, so the map's tiles start at "origin" and not at the room's corner.
LAUNDRY = {
    "root": "Laundry",
    "size": (6.4, 3.6),
    "origin": (0.4, -0.2),
    "tiles": (6, 4),
    "ambient": (0.46, 0.53, 0.66, 0.56),
    "overhead": ["Line"],
    "not_on_people": ["ArchDay"], "only_on_things": ["CopperFire", "CopperLamp", "TroughLamp"],
    "only_on_people": ["CopperFirePeople", "CopperLampPeople", "TroughLampPeople", "ArchDayPeople"], "falloff": {"CopperLamp": 1.5, "TroughLamp": 1.4},
    "flicker": {"CopperFire": 0.2, "CopperFirePeople": 0.2, "CopperLamp": 0.06, "CopperLampPeople": 0.06, "TroughLamp": 0.06, "TroughLampPeople": 0.06},
    # Tiles counted from "origin". One wide from the arch past the copper, then two wide to the trough.
    "clear": [(1, 1), (2, 1), (3, 1), (1, 2), (2, 2), (3, 2), (4, 2), (5, 2)],
    # Where people can work: two at the trough facing west, one at the tub facing east.
    "marks": {"DoorMark": ((5.9, 0, 2.3), 90), "spot_trough_a": ((1.24, 0, 1.15), 90), "spot_trough_b": ((1.24, 0, 2.4), 90), "spot_tub": ((4.1, 0, 1.2), -90), "LadderMark": ((1.9, 0, 1.3), 0)},
    "routes": [("arch to trough", (5.9, 2.3), (1.9, 2.3)), ("arch to ladder", (5.9, 2.3), (1.9, 1.3))],
    "things": [
        ("laundry_floor", ".", (0, 0, 0)), ("laundry_step", ".", (0, 0, 0)), ("laundry_north", N, (0, 0, 0)), ("laundry_west", W, (0, 0, 0)), ("laundry_east", E, (0, 0, 0)), ("laundry_south", S, (0, 0, 0)),
        # What the street sees through the arch: the copper, the lamp over it and the tub behind it.
        ("laundry_copper", T, (5.86, 0, 1.0), 90), ("laundry_tub", T, (4.92, 0, 1.12), 20), ("laundry_arm", N, (5.88, 2.02, 0.34)), ("wall_lamp", T, (5.88, 2.02, 1.0)),
        # West: the trough. North: ladder, coal, mangle, water.
        ("laundry_trough", T, (0, 0, 1.75), 90), ("wall_lamp", W, (0.2, 2.05, 1.85)), ("wall_peg", W, (0.06, 2.05, 1.85), 90),
        ("laundry_ladder", N, (1.3, 0, 0.6)), ("laundry_coal", T, (2.38, 0, 0.0)), ("laundry_mangle", T, (3.72, 0, 0.0)), ("laundry_butt", T, (4.98, 0, 0.36), 30),
        # South: dirty wash, folding table, baskets, lye.
        ("laundry_heap", T, (1.28, 0, 3.2), 10), ("laundry_table", T, (2.62, 0, 3.27)), ("laundry_rack", T, (4.3, 0, 3.56), 180), ("laundry_lye", T, (5.98, 0, 3.24), -70),
        ("laundry_bundle_a", T, (2.2, 0.52, 3.24), 4), ("laundry_bundle_a", T, (2.62, 0.525, 3.28), -5), ("laundry_bundle_b", T, (3.06, 0.525, 3.24), 8), ("laundry_bundle_a", T, (2.62, 0.75, 3.28), 9),
        ("laundry_basket_a", T, (3.82, 0.52, 3.38), -84), ("laundry_basket_b", T, (4.3, 0.52, 3.38), -100), ("laundry_basket_c", T, (4.78, 0.52, 3.38), -80), ("laundry_basket_b", T, (4.05, 0.22, 3.07), -96), ("laundry_basket_a", T, (4.56, 0.22, 3.07), -88),
        ("laundry_soap", N, (4.6, 1.42, 0.0)), ("laundry_bats", W, (0.0, 1.5, 2.72), 90),
        ("laundry_rail", "Line", (4.4, 2.0, 0), -90), ("laundry_cord", "Line", (0, 2.02, 0.92)),
    ],
    "items": [
        ("clothes_cord", "Washing1", "Line", (0.86, 1.96, 0.92)),
        ("pegs_apron", "Apron", W, (0.06, 1.62, 1.2), 90), ("pegs_clothes", "Pegs", W, (0.0, 1.62, 0.62), 90), ("boots", "Boots", T, (5.36, 0, 3.42), 150),
        ("bucket", "Bucket1", T, (4.5, 0, 0.44), 30), ("bucket", "Bucket2", T, (1.7, 0, 0.5), 70), ("leak_bucket", "Bucket3", T, (5.4, 0, 3.02), 0),
        ("jar_a", "Jar1", N, (5.68, 1.08, 0.2)), ("jar_c", "Jar2", N, (5.86, 1.08, 0.18), 50), ("basket_b", "MangleBasket", T, (3.44, 0, 0.42), 4), ("broom", "Broom", T, (5.42, 0, 0.3), 0, 9),
        ("washbasin", "Basin", T, (0.42, 0, 3.4), 0),
    ],
    "scenes": [("laundry_steam", "Steam", T, (5.86, 0.9, 1.0)), ("laundry_haze", "Haze", T, (2.6, 1.75, 1.6))],
    "lights": [
        ("CopperFire", ".", (6.75, 0.5, 1.0), (1, 0.62, 0.34), 3.4, 3.8, False), ("CopperLamp", ".", (5.75, 1.45, 1.2), (1, 0.79, 0.57), 5.0, 5.6, True), ("TroughLamp", ".", (0.62, 1.5, 1.85), (1, 0.79, 0.57), 3.8, 4.6, True),
        ("ArchDay", ".", (6.9, 1.9, 1.9), DUSK, 9, 7.5, True, (3.2, 0, 2.2), 40), ("Glow", ".", (3.2, 1.8, 2.2), DUSK, 0.5, 4.6, False),
        # The copper's lamp and the day through the arch again, weaker, for the people who stand right beside them.
        ("CopperLampPeople", ".", (5.75, 1.45, 1.2), (1, 0.79, 0.57), 1.4, 5.6, False), ("CopperFirePeople", ".", (6.75, 0.5, 1.0), (1, 0.62, 0.34), 0.9, 3.4, False),
        ("TroughLampPeople", ".", (0.62, 1.5, 1.85), (1, 0.79, 0.57), 1.5, 4.4, False), ("ArchDayPeople", ".", (6.9, 1.9, 1.9), DUSK, 1.2, 7.5, False, (3.2, 0, 2.2), 40),
    ],
    "solids": [((5.86, 0.45, 1.0), (1.04, 0.9, 1.04)), ((4.92, 0.25, 1.12), (0.78, 0.5, 0.78)), ((0.41, 0.3, 1.75), (0.82, 0.62, 3.0)), ((1.3, 1.0, 0.35), (0.5, 2.0, 0.6)), ((2.38, 0.3, 0.36), (0.92, 0.6, 0.7)), ((3.72, 0.5, 0.4), (1.5, 1.0, 0.72)), ((4.98, 0.36, 0.36), (0.6, 0.72, 0.6)),
               ((1.28, 0.25, 3.2), (0.95, 0.5, 0.75)), ((2.62, 0.3, 3.27), (1.5, 0.6, 0.54)), ((4.3, 0.3, 3.22), (1.52, 0.8, 0.68)), ((5.98, 0.4, 3.24), (0.75, 0.8, 0.55)), ((1.7, 0.2, 0.5), (0.4, 0.4, 0.4))],
}


CHAPEL = {
    "root": "Chapel",
    "size": (4, 7),
    # The step the altar stands on, and the post that props the west wall.
    "frame": [(0, 0, 4, 1.0), (0.16, 4.47, 0.56, 4.77)],
    "tall": 3.0,
    "ambient": (0.47, 0.54, 0.63, 0.62),
    # Aveline's statue is the game's save point. The field stands it on its block behind the altar, at x 2, z 0.33, 0.45 up, from the map's save spot and SavePointInset and SavePointLift in ward_field.tscn.
    # Each part is one thing the room says about the people who come here. Take a part's name out and its things and lights go with it.
    "parts": ["Gifts", "Lamps"],
    # Two tiles wide from the door to the step. The ends of the pews reach 7 cm into them.
    "clear": [(1, 6), (2, 6), (1, 5), (2, 5), (1, 4), (2, 4), (1, 3), (2, 3), (1, 2), (2, 2), (1, 1), (2, 1)],
    "marks": {"DoorMark": ((1.5, 0, 6.5), 180), "spot_figure": ((2.0, 0, 1.5), 180)},
    # The coloured light falls on the floor and the pews. On people it would be a glare.
    "not_on_people": ["GlassNear", "GlassMiddle", "AltarLight"],
    "routes": [("door to figure", (1.5, 6.5), (2.0, 1.5))],
    "things": [
        ("chapel_floor", ".", (0, 0, 0)), ("chapel_step", ".", (0, 0, 0)), ("chapel_dais", ".", (0, 0, 0)), ("chapel_runner", ".", (0, 0, 0)),
        ("chapel_north", N, (0, 0, 0)), ("chapel_west", W, (0, 0, 0)), ("chapel_east", E, (0, 0, 0)), ("chapel_south", S, (0, 0, 0)),
        ("chapel_altar", T, (2.0, 0.14, 0.86)),
        # Five rows. No two pews are as they were made: propped, mended, without a back, fallen apart. A fall from the vault took the second one on the east side.
        ("chapel_pew_a", T, (0.54, 0.025, 2)), ("chapel_pew_d", T, (3.46, 0.025, 2)), ("chapel_pew_d", T, (0.54, 0.025, 2.75)),
        ("chapel_pew_b", T, (0.54, 0.025, 3.5)), ("chapel_pew_a", T, (3.46, 0.025, 3.5)), ("chapel_pew_e", T, (0.54, 0.025, 4.25)),
        ("chapel_pew_e", T, (3.46, 0.025, 4.25)), ("chapel_pew_c", T, (0.54, 0.025, 5)), ("chapel_pew_f", T, (3.46, 0.025, 5)),
        ("chapel_fall", T, (3.48, 0, 2.72)), ("chapel_ivy", W, (0, 0, 0)), ("chapel_weeds", ".", (0, 0, 0)),
        ("chapel_post", W, (0.36, 0.025, 4.62)), ("chapel_rubble", T, (3.55, 0, 6.5), 180),
        ("chapel_gifts", "Gifts", (3.42, 0.14, 0.74), 8),
        ("chapel_lamp", "Lamps", (2.0, 0.872, 0.86)), ("chapel_candles", "Lamps", (3.35, 0.14, 0.3)), ("chapel_stand", "Lamps", (1.02, 0.14, 0.82)),
    ],
    "items": [("carved_toy", "Toy", "Gifts", (3.76, 0.14, 0.62), 30), ("candle_stub", "Stub", "Gifts", (2.25, 0.872, 0.92)), ("bucket", "Bucket", T, (0.42, 0, 6.12), 40), ("broom", "Broom", W, (0.12, 0, 6.72), 80, 8)],
    "lights": [
        # The old glass on the west side lays its colours across the pews and the aisle. Grey day comes between the boards on the east side and past the door.
        ("GlassNear", ".", (0.25, 2.3, 0.95), (0.85, 0.9, 1.0), 17, 7, True, (2.3, 0, 2.2), 30, "chapel_light"), ("GlassMiddle", ".", (0.25, 2.4, 3.48), (0.85, 0.9, 1.0), 8, 7, True, (2.3, 0, 4.1), 30, "chapel_light_b"),
        ("BoardDay", ".", (3.9, 1.7, 3.48), (0.72, 0.8, 0.9), 3, 5, True, (1.6, 0, 3.4), 30), ("DoorDay", ".", (1.5, 1.6, 7.5), (0.72, 0.8, 0.9), 2.2, 4.2, False), ("Fill", ".", (2.0, 2.4, 3.6), (0.7, 0.78, 0.88), 0.9, 5.5, False),
        ("AltarLight", "Lamps", (2.0, 1.9, 1.6), (1, 0.78, 0.54), 2.5, 3.3, True), ("StandLight", "Lamps", (1.02, 1.6, 0.95), (1, 0.7, 0.42), 0.8, 2.3, False), ("StandLight2", "Lamps", (3.3, 1.1, 0.6), (1, 0.7, 0.42), 0.7, 2.2, False),
    ],
    "solids": [((2.0, 0.6, 0.45), (4.0, 1.2, 1.1)), ((0.5, 0.4, 3.5), (1.0, 0.8, 3.6)), ((3.5, 0.4, 3.5), (1.0, 0.8, 3.6)), ((0.36, 1.5, 4.62), (0.4, 3.0, 0.3)), ((3.55, 0.3, 6.5), (0.9, 0.6, 0.8))],
}


def place(at, turn=0.0, lean=0.0):
    c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    p, q = math.cos(math.radians(lean)), math.sin(math.radians(lean))
    # Turn about Y, after leaning the top back towards -Z.
    m = (c, -s * q, s * p, 0, p, q, -s, -c * q, c * p)
    return "Transform3D(%s)" % ", ".join("%.4g" % (v + 0.0) for v in m + tuple(at))


def aim(at, to):
    f = [a - b for a, b in zip(at, to)]
    n = math.sqrt(sum(v * v for v in f)); z = [v / n for v in f]
    r = math.hypot(z[0], z[2]); x = [z[2] / r, 0, -z[0] / r]
    y = [z[1] * x[2] - z[2] * x[1], z[2] * x[0] - z[0] * x[2], z[0] * x[1] - z[1] * x[0]]
    return "Transform3D(%s)" % ", ".join("%.4g" % v for v in (x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2]) + tuple(at))


def walls(room):
    """The nodes that take a wall away while it stands between the camera and the floor."""
    w, d = room["size"]
    h = room.get("tall", 2.2)
    here = [s for s in (N, E, S, W) if any(t[1] == s for t in room["things"])]
    foot = {N: ((0, 0, -0.24), (w, h, 0.24)), E: ((w, 0, 0), (0.24, h, d)), S: ((0, 0, d), (w, h, 0.24)), W: ((-0.24, 0, 0), (0.24, h, d))}
    out = ['[node name="Walls" type="Node3D" parent="." node_paths=PackedStringArray("Houses", "Zones")]\nscript = ExtResource("cutaway")\nHouses = [%s]\nZones = [NodePath("../Inside")]\nOverhang = 0.0\n' % ", ".join('NodePath("Cut_%s")' % s for s in here)]
    for s in here:
        at, size = foot[s]
        out.append('[node name="Cut_%s" type="Node3D" parent="Walls" node_paths=PackedStringArray("Floors", "Lids")]\ntransform = %s\nscript = ExtResource("cut")\nSize = Vector3(%g, %g, %g)\nFloors = [NodePath("Foot"), NodePath("../../%s")]\nLids = [NodePath("Foot"), NodePath("Foot")]\nTops = PackedFloat32Array(0, %g)\n' % (s, place(at), *size, s, h))
        out.append('[node name="Foot" type="Node3D" parent="Walls/Cut_%s"]\n' % s)
    out.append('[node name="Inside" type="Area3D" parent="."]\ntransform = %s\ncollision_layer = 0\ncollision_mask = 2\nmonitorable = false\n' % place((w / 2, 1, d / 2)))
    out.append('[node name="Shape" type="CollisionShape3D" parent="Inside"]\nshape = SubResource("inside")\n')
    return out


def picture(name, room, seed, floor, letter, exits):
    """The map: all of the room is floor but its holes. What stands on it has colliders of its own (solids).
    Every room has a floor number of its own. The game builds all maps of one floor together, side by side.
    The picture starts at the room's corner, which is tile -1, -1 of the map: the landmark scenes put the room there."""
    w, d = room.get("tiles", room["size"])
    rows = [["," for _ in range(w)] for _ in range(d)]
    for (x, z), c in letter.items(): rows[z][x] = c
    # The terrain lays ground over every tile outside the map and leaves the empty ones inside it open. A tile past the far wall, which nobody can
    # reach, keeps a hole in the floor inside the map.
    for x, z in room.get("holes", []): rows[z][x:] = [" ", ","]
    wide = max(len(r) for r in rows)
    text = "screen: %s\nbiome: ward\nseed: %d\nstart: A\nfloor: %d\norigin: -1 -1\n%s\n\n%s\n" % (name, seed, floor, "\n".join(exits), "\n".join("".join(r).ljust(wide) for r in rows))
    (ROOT / "assets/world/screens").mkdir(parents=True, exist_ok=True)
    (ROOT / "assets/world/screens" / (name + ".txt")).write_text(text, encoding="utf-8", newline="\n")


def exits_of(name, first):
    """The exit lines the map has now, so that a new run keeps a link made from the street's side. A map not written yet gets the first ones."""
    at = ROOT / "assets/world/screens" / (name + ".txt")
    found = [line for line in at.read_text(encoding="utf-8").splitlines() if line.startswith("exit:")] if at.exists() else []
    return found or first


def surround(room):
    """Black over the street's ground, from the room's edge outward. It lies between that ground and the room's floor.
    The ground swells with the map's seed. Seed 72018 leaves it flat round both rooms; others push it up through the floor."""
    w, d = room["size"]
    far, y = 60, -0.005
    sides = [((w / 2, y, -far / 2), (w + 2 * far, far)), ((w / 2, y, d + far / 2), (w + 2 * far, far)), ((-far / 2, y, d / 2), (far, d)), ((w + far / 2, y, d / 2), (far, d))]
    turns = [(0, 0)] * 4
    if "ground_rise" in room:
        # The ground swells a few metres out, where the lamps still reach it. The black climbs away from the room at this many degrees and covers it.
        lean, y = room["ground_rise"], -0.005
        up, out = far / 2 * math.sin(math.radians(lean)), far / 2 * math.cos(math.radians(lean))
        sides = [((w / 2, y + up, -out), (w + 2 * far, far)), ((w / 2, y + up, d + out), (w + 2 * far, far)), ((-out, y + up, d / 2), (d + 2 * far, far)), ((w + out, y + up, d / 2), (d + 2 * far, far))]
        turns = [(180, lean), (0, lean), (-90, lean), (90, lean)]
    shapes = ['[sub_resource type="StandardMaterial3D" id="dark"]\nshading_mode = 0\nalbedo_color = Color(0, 0, 0, 1)\n']
    shapes += ['[sub_resource type="PlaneMesh" id="dark%d"]\nmaterial = SubResource("dark")\nsize = Vector2(%g, %g)\n' % (i, *size) for i, (_, size) in enumerate(sides)]
    nodes = ['[node name="Surround" type="Node3D" parent="."]\n']
    nodes += ['[node name="Dark%d" type="MeshInstance3D" parent="Surround"]\ntransform = %s\nmesh = SubResource("dark%d")\ncast_shadow = 0\n' % (i + 1, place(at, *turns[i]), i) for i, (at, _) in enumerate(sides)]
    # The room's own ambient light, inside its walls alone. The look (scenes/looks/ward_loft.tscn, ward_forge.tscn) has none, so the land outside stays dark.
    r, g, b, energy = room["ambient"]
    nodes.append('[node name="RoomAmbient" type="ReflectionProbe" parent="."]\ntransform = %s\nblend_distance = 0.0\nintensity = 0.0\nsize = Vector3(%g, 5, %g)\ninterior = true\ncull_mask = 0\nambient_mode = 2\nambient_color = Color(%g, %g, %g, 1)\nambient_color_energy = %g\n' % (place((w / 2, 1.0, d / 2)), w + 0.5, d + 0.5, r, g, b, energy))
    return shapes, nodes


# Nobody bumps into these: they hang, lie flat, lean on a wall or stand in a doorway.
NOT_SOLID = ("_floor", "_step", "_ground", "_view", "_lid", "_door", "_door_frame", "_door_arch", "_window", "_soap", "_weeds", "_ivy", "_runner", "broom", "boots", "rug", "rope_coil", "chapel_post", "forge_hood")
# Metres over the floor from which a thing stands on another one, and metres across under which it is too small to stop anyone.
LIFTED, SMALL = 0.3, 0.3


def model_path(model):
    path = "res://assets/models/scenery/%s.res" % (model if "/" in model else "ward/" + model)
    return path.replace("scenery/ward/../room_cuts/", "room_cuts/").replace("scenery/../room_cuts/", "room_cuts/")


def solids(room):
    """The outlines of all that stands in a room, in its own metres: its things and items, the parts of its frame, and its four walls."""
    stands = [(t[0], t[2], (t + (0,))[3]) for t in room["things"] if t[2] != (0, 0, 0)] + [(t[0], t[3], (t + (0,))[4]) for t in room["items"]]
    stands = [t for t in stands if t[1][1] < LIFTED and not t[0].endswith(NOT_SOLID)]
    outlines = footprint.measure(sorted({model_path(t[0]) for t in stands}))
    found = [footprint.turned(outlines[model_path(m)], at[0], at[2], turn) for m, at, turn in stands if footprint.wide(outlines[model_path(m)]) >= SMALL]
    w, d = room["size"]
    walls = [(-1, -1, w + 1, 0), (-1, d, w + 1, d + 1), (-1, 0, 0, d), (w, 0, w + 1, d)]
    return found + [footprint.box(*b) for b in list(room.get("frame", [])) + walls]


def lights(room):
    nodes = []
    for l in room["lights"]:
        home = "Lights" if l[1] == "." else l[1]
        kind = "Spot" if len(l) > 7 else "Omni"
        k = kind.lower()
        s = '[node name="%s" type="%sLight3D" parent="%s"]\ntransform = %s\nlight_color = Color(%g, %g, %g, 1)\nlight_energy = %g\nlight_specular = 0.0\n' % (l[0], kind, home, aim(l[2], l[7]) if kind == "Spot" else place(l[2]), *l[3], l[4])
        if l[6]: s += "shadow_enabled = true\nshadow_bias = 0.03\nshadow_normal_bias = 0.4\nshadow_blur = 1.5\n"
        # The unit sprites are on render layer 2. The strongest lights bleach them, so those leave them to the glows and the ambient light.
        if l[0] in room.get("not_on_people", []): s += "light_cull_mask = 4294967293\n"
        if l[0] in room.get("only_on_people", []): s += "light_cull_mask = 2\n"
        # Lamps too strong for any person, whose share comes from a weaker light in the same place.
        if l[0] in room.get("only_on_things", []): s += "light_cull_mask = 4294967285\n"
        s += "%s_range = %g\n" % (k, l[5])
        s += "spot_angle = %g\nspot_angle_attenuation = 0.8\n" % l[8] if kind == "Spot" else "omni_attenuation = %g\n" % room.get("falloff", {}).get(l[0], 1.2)
        # The picture a spot throws, as light through coloured glass.
        if len(l) > 9: s += 'light_projector = ExtResource("%s")\n' % l[9]
        # A flame's light moves a little: the share of its energy it swings by.
        if l[0] in room.get("flicker", {}): s += 'script = ExtResource("flicker")\nEnergySwing = %g\nRate = 1.3\n' % room["flicker"][l[0]]
        nodes.append(s)
    return nodes


def write(name, room, note):
    game = (ROOT / "scripts/world/HouseCutaway.cs").exists()
    models, boxes, nodes, seen, wanting = [], [], [], {}, []
    for t in room["things"]:
        model, parent, at, turn, lean = (t + (0, 0))[:5]
        seen[model] = seen.get(model, 0) + 1
        nodes.append('[node name="%s" type="MeshInstance3D" parent="%s"]\ntransform = %s\nmesh = ExtResource("%s")\n%s'
                     % ("".join(p.title() for p in model.split("_")) + (str(seen[model]) if seen[model] > 1 else ""), parent, place(at, turn, lean), model, "cast_shadow = 0\n" if model.endswith("_view") else ""))
        models.append(model)
    for t in room["items"]:
        model, node, parent, at, turn, lean = (t + (0, 0))[:6]
        there = ((WARD.parent if "/" in model else WARD) / (model + ".res")).exists()
        nodes.append('[node name="%s" type="%s" parent="%s"]\ntransform = %s\n%s' % (node, "MeshInstance3D" if there else "Marker3D", parent, place(at, turn, lean), 'mesh = ExtResource("%s")\n' % model if there else ""))
        if there: models.append(model)
        else: wanting.append(model)
    for scene, node, parent, at in room.get("scenes", []):
        nodes.append('[node name="%s" parent="%s" instance=ExtResource("%s")]\ntransform = %s\n' % (node, parent, scene, place(at)))
    if "marks" in room:
        nodes.append('[node name="Marks" type="Node3D" parent="."]\n')
        nodes += ['[node name="%s" type="Marker3D" parent="Marks"]\ntransform = %s\n' % (n, place(*v)) for n, v in room["marks"].items()]
    nodes += lights(room)
    # A centimetre short of the walls: a wall whose own line holds a point of the zone can count as in front of it and be cut away.
    if game: boxes.append('[sub_resource type="BoxShape3D" id="inside"]\nsize = Vector3(%g, 3, %g)\n' % tuple(v - 0.02 for v in room["size"]))
    if game:
        shapes, dark = surround(room)
        boxes += shapes
        nodes += dark
    if game:
        shapes, bodies = footprint.body(solids(room))
        boxes += shapes
        nodes += bodies
    # The boxes serve the checks in the draft project.
    for i, (at, size) in enumerate([] if game else room["solids"]):
        boxes.append('[sub_resource type="BoxShape3D" id="solid%d"]\nsize = Vector3(%g, %g, %g)\n' % (i, *size))
        nodes.append('[node name="Solid%d" type="CollisionShape3D" parent="Solids"]\ntransform = %s\nshape = SubResource("solid%d")\n' % (i + 1, place(at), i))
    head = ["[gd_scene format=3]\n", note]
    ext = ['[ext_resource type="ArrayMesh" path="res://assets/models/scenery/%s.res" id="%s"]' % (m if "/" in m else "ward/" + m, m) for m in dict.fromkeys(models)]
    ext += ['[ext_resource type="PackedScene" path="res://scenes/props/%s.tscn" id="%s"]' % (s[0], s[0]) for s in room.get("scenes", [])]
    ext += ['[ext_resource type="Texture2D" path="res://assets/models/scenery/ward/%s.res" id="%s"]' % (n, n) for n in dict.fromkeys(l[9] for l in room["lights"] if len(l) > 9)]
    if "flicker" in room: ext.append('[ext_resource type="Script" path="res://scripts/props/FlickerLight.cs" id="flicker"]')
    if game: ext += ['[ext_resource type="Script" path="res://scripts/world/HouseCutaway.cs" id="cutaway"]', '[ext_resource type="Script" path="res://scripts/world/CutHouse.cs" id="cut"]']
    frame = ['[node name="%s" type="Node3D"]\n' % room["root"]]
    frame += ['[node name="%s" type="Node3D" parent="."]\n' % s for s in [N, E, S, W] if any(t[1] == s for t in room["things"])]
    frame += ['[node name="Things" type="Node3D" parent="."]\n', '[node name="Lights" type="Node3D" parent="."]\n']
    frame += ['[node name="%s" type="Node3D" parent="." groups=["overhead_part"]]\n' % s for s in room.get("overhead", [])]
    frame += ['[node name="%s" type="Node3D" parent="."]\n' % s for s in room.get("parts", [])]
    frame += walls(room) if game else ['[node name="Solids" type="StaticBody3D" parent="."]\ncollision_mask = 0\n']
    text = "\n".join(head + ["\n".join(ext) + "\n"] + boxes + frame + nodes)
    (ROOT / "scenes/world/landmarks" / name).write_text(text, encoding="utf-8", newline="\n")
    print(name, len(room["things"]), "models,", len(room["items"]) - len(wanting), "items in,", "waiting for:", " ".join(sorted(set(wanting))) or "none")


if __name__ == "__main__":
    asked = sys.argv[1:] or ["loft", "forge", "home", "laundry", "chapel"]
    if "loft" in asked:
        write("loft_room.tscn", LOFT, "; The Player's loft over the tavern. Written by tools/art/lower_ward/rooms/make_scenes.py: change the table there.\n")
        picture("w4_loft", LOFT, 72018, 4, {(4, 3): "A"}, ["exit: A -> w2_tavern:C hatch e"])
    if "forge" in asked:
        write("forge_room.tscn", FORGE, "; The Father's hidden forge. Written by tools/art/lower_ward/rooms/make_scenes.py: change the table there.\n")
        picture("w3_forge", FORGE, 72018, 3, {(5, 6): "A"}, ["exit: A -> w1_ward:B door s"])
    if "home" in asked:
        write("home_room.tscn", HOME, "; The neighbour's one room. Written by tools/art/lower_ward/rooms/make_scenes.py: change the table there.\n")
        picture("w5_neighbour", HOME, 72018, 1, {(2, 3): "A"}, ["exit: A -> w1_ward:D door s"])
    if "laundry" in asked:
        write("laundry_room.tscn", LAUNDRY, "; The washhouse. Written by tools/art/lower_ward/rooms/make_scenes.py: change the table there.\n")
        picture("w6_washhouse", LAUNDRY, 72018, 6, {(5, 2): "A"}, exits_of("w6_washhouse", ["exit: A -> title door e"]))
    if "chapel" in asked:
        write("chapel_room.tscn", CHAPEL, "; The old chapel. Written by tools/art/lower_ward/rooms/make_scenes.py: change the table there.\n")
        picture("w7_chapel", CHAPEL, 72018, 7, {(1, 6): "A", (1, 1): "1"}, exits_of("w7_chapel", ["exit: A -> title door s"]) + ["spot: 1 save save_w7 2x1"])
