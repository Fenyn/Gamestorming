"""Import the ground, walls and props of the cave, snow, crypt, swamp, desert and tomb rooms, and the props that stand on the squares of
authored rooms in every theme.

Ground fields span 4x4 board tiles. They keep the light and dark pattern of a hand-painted source and take one
target colour, as the forest's do (import_goldenskull.py). Walls and props are crops of the Winlu sheets at their
own size. Run from anywhere, then run a Godot --import pass:

    python tools/art/import_rooms.py
"""
import pathlib
import random

import numpy as np
from PIL import Image, ImageFilter

from import_goldenskull import recolour

PROJECT = pathlib.Path(__file__).resolve().parents[2]
TEXTURES = PROJECT / "assets/textures/terrain"
DECOR = PROJECT / "assets/sprites/decor"
FIELD_PX = 256

GOLDEN_SKULL = pathlib.Path(
    "F:/UnityNVME/Art/Sprites/Golden Skull/GoldenSkull_3DStarterPack_v01_Textures_PNG/Textures_PNG")
STYLIZED = pathlib.Path("F:/UnityNVME/Art/Materials/Stylized_GrassAndDirt/JPEG")
WINLU = pathlib.Path("F:/UnityNVME/Art/Sprites/Winlu")
DUNGEON = WINLU / "Winlu Fantasy Dungeon/tilesets"
WINTER = WINLU / "Winlu Fantasy Exterior Winter/tilesets"
MARSH = WINLU / "Winlu Fantasy Swamp"
DESERT = WINLU / "Winlu Desert Exterior"
PALACE = WINLU / "Winlu Desert Interior"

# output: (source, target colour, spread, copies along each side)
FIELDS = {
    "cave/rock_field": (GOLDEN_SKULL / "T_Dirt_01.png", (92, 84, 74), 13, 2),
    "cave/cap": (GOLDEN_SKULL / "T_LavaStone_01.png", (62, 56, 50), 8, 2),
    "crypt/slab_field": (GOLDEN_SKULL / "T_Stone_Pattern_Two_01.png", (82, 85, 88), 12, 2),
    "crypt/cap": (GOLDEN_SKULL / "T_Stone_01.png", (54, 56, 60), 8, 2),
    "snow/snow_field": (STYLIZED / "Stylized_HandpaintedGrass_01/Stylized_HandpaintedGrass_01_basecolor.jpg", (196, 208, 220), 8, 1),
    "snow/ice_field": (GOLDEN_SKULL / "T_LavaStone_01.png", (126, 172, 198), 13, 2),
    "swamp/grass_field": (STYLIZED / "Stylized_HandpaintedGrass_01/Stylized_HandpaintedGrass_01_basecolor.jpg", (70, 92, 52), 13, 1),
    "swamp/earth_field": (GOLDEN_SKULL / "T_Dirt_01.png", (92, 78, 54), 13, 2),
    "swamp/mud_field": (GOLDEN_SKULL / "T_Dirt_01.png", (58, 54, 36), 12, 2),
    "swamp/slab_field": (GOLDEN_SKULL / "T_Stone_Pattern_Two_01.png", (84, 106, 94), 13, 2),
    "desert/sand_field": (GOLDEN_SKULL / "T_Sand_02.png", (204, 172, 120), 9, 1),
    "desert/road_field": (GOLDEN_SKULL / "T_Sand_01.png", (172, 136, 92), 12, 1),
    "desert/paving_field": (GOLDEN_SKULL / "T_Stone_Cobble_01.png", (166, 142, 106), 15, 2),
    "tomb/floor_field": (GOLDEN_SKULL / "T_Stone_Pattern_03.png", (164, 128, 84), 16, 2),
    "tomb/cap": (GOLDEN_SKULL / "T_Sand_01.png", (92, 70, 46), 8, 2),
}

# output: (sheet, box). Each repeats every metre.
WALLS = {
    "cave/rock_side": (DUNGEON / "Fantasy_Dungeon_A4.png", (24, 168, 72, 216)),
    "crypt/brick_side": (DUNGEON / "Fantasy_Dungeon_A4.png", (216, 408, 264, 456)),
    "swamp/bank_side": (MARSH / "tilesets/Fantasy_swamp_A5.png", (240, 336, 288, 384)),
    "swamp/brick_side": (MARSH / "tilesets/Fantasy_swamp_A5.png", (48, 192, 96, 240)),
    "desert/cliff_side": (DESERT / "tilesets/Fantasy_Desert_A5.png", (48, 672, 96, 720)),
    "tomb/block_side": (DESERT / "tilesets/Fantasy_Desert_A4.png", (216, 528, 264, 576)),
    "tomb/frieze": (DESERT / "tilesets/Fantasy_Desert_A5.png", (240, 0, 288, 48)),
    "snow/cliff_side_top": (WINTER / "Fantasy_Outside_A5_snow.png", (48, 432, 96, 480)),
    "snow/cliff_side": (WINTER / "Fantasy_Outside_A5_snow.png", (144, 480, 192, 528)),
}

DUNGEON_B, DUNGEON_C, DUNGEON_D, DUNGEON_E = (DUNGEON / f"Fantasy_Dungeon_{s}.png" for s in "BCDE")
EXTERIOR_D = WINLU / "Winlu Fantasy Exterior/Winlu Fantasy Exterior/tilesets/Fantasy_Outside_D_NoShadow.png"
EXTERIOR_C = EXTERIOR_D.with_name("Fantasy_Outside_C.png")
EXTERIOR = EXTERIOR_D.parents[1]
SNOW_C = WINTER / "Fantasy_Outside_C_snow.png"
SNOW_D = WINTER / "Fantasy_Outside_D_snow_NoShadow.png"
DESERT_C, DESERT_D, DESERT_E = (DESERT / f"tilesets/Fantasy_Desert_{s}.png" for s in "CDE")
PALACE_D, PALACE_E = (PALACE / f"tilesets/Fantasy_Inside2_{s}.png" for s in "DE")
DESERT_STATUE, DESERT_STATUE_2 = (DESERT / f"characters/!$Desert_Statue{s}.png" for s in ("", "2"))
SWAMP_B, SWAMP_C, SWAMP_D, SWAMP_E = (MARSH / f"tilesets/Fantasy_{s}.png" for s in ("swamp_B", "swamp_C", "Swamp_D", "swamp_E"))

# output: (sheet, box). The largest connected shape in the box is kept, so a neighbour that leans in is not.
PROPS = {
    "cave/boulder_a": (DUNGEON_B, (485, 200, 524, 236)),
    "cave/boulder_b": (DUNGEON_B, (532, 326, 571, 362)),
    "cave/rock_heap": (DUNGEON_B, (582, 348, 669, 422)),
    "cave/spire_a": (DUNGEON_B, (534, 194, 570, 265)),
    "cave/spire_b": (DUNGEON_B, (633, 199, 665, 266)),
    "cave/spire_c": (DUNGEON_B, (676, 362, 714, 432)),
    "cave/slab_a": (DUNGEON_B, (719, 346, 762, 376)),
    "cave/slab_b": (DUNGEON_B, (724, 390, 766, 419)),
    "cave/pebble": (DUNGEON_B, (456, 200, 478, 217)),
    "rooms/web": (DUNGEON_E, (384, 624, 480, 720)),
    "rooms/web_tuft": (DUNGEON_E, (435, 731, 479, 747)),
    "rooms/web_strand": (DUNGEON_E, (480, 576, 528, 672)),
    "rooms/crate": (DUNGEON_D, (578, 640, 622, 700)),
    "rooms/crate_turned": (DUNGEON_D, (671, 640, 721, 713)),
    "rooms/barrel": (DUNGEON_D, (627, 451, 668, 510)),
    "rooms/barrel_broken": (DUNGEON_D, (579, 359, 623, 414)),
    "rooms/refuse_crate": (DUNGEON_D, (482, 257, 576, 323)),
    "rooms/sacks": (DUNGEON_D, (384, 657, 480, 695)),
    "rooms/sack_split": (DUNGEON_D, (385, 720, 422, 748)),
    "trees/snow_round": (SNOW_D, (0, 1, 174, 220)),
    "trees/snow_pine": (SNOW_D, (248, 480, 379, 747)),
    "trees/snow_bare": (SNOW_D, (159, 106, 336, 327)),
    "trees/snow_bush": (SNOW_D, (254, 6, 366, 95)),
    "snow/rock_a": (SNOW_D, (528, 144, 580, 192)),
    "snow/rock_b": (SNOW_D, (432, 260, 480, 319)),
    "snow/rock_c": (SNOW_D, (384, 240, 432, 288)),
    "snow/rock_low": (SNOW_D, (481, 306, 527, 335)),
    "snow/drift_a": (SNOW_D, (432, 335, 480, 371)),
    "snow/drift_b": (SNOW_D, (481, 336, 527, 385)),
    "snow/drift_c": (SNOW_D, (528, 349, 576, 384)),
    "snow/log": (SNOW_D, (672, 247, 767, 288)),
    "snow/wagon": (SNOW_C, (480, 300, 578, 386)),
    "snow/crate": (SNOW_C, (240, 198, 288, 289)),
    "snow/crate_low": (SNOW_C, (338, 210, 382, 272)),
    "snow/barrel": (SNOW_C, (192, 399, 236, 458)),
    "snow/barrels": (SNOW_C, (242, 590, 336, 672)),
    "snow/woodpile": (SNOW_C, (383, 220, 528, 288)),
    "forest/column": (DUNGEON_C, (436, 535, 478, 672)),
    "forest/column_broken": (DUNGEON_C, (486, 574, 526, 672)),
    "forest/log": (EXTERIOR_D, (672, 244, 768, 288)),
    "forest/log_fallen": (EXTERIOR_D, (684, 284, 768, 366)),
    "forest/stump": (EXTERIOR_D, (0, 288, 48, 364)),
    "forest/rock_mossy": (EXTERIOR_D, (382, 238, 432, 288)),
    "forest/log_stack": (EXTERIOR_C, (384, 218, 528, 285)),
    "forest/logs_upright": (EXTERIOR_C, (532, 240, 575, 288)),
    "forest/axe_stump": (EXTERIOR_C, (576, 214, 624, 288)),
    "forest/firewood": (EXTERIOR_C, (626, 192, 672, 237)),
    "forest/log_rack": (EXTERIOR_C, (624, 240, 768, 322)),
    "forest/cart": (EXTERIOR_C, (480, 300, 575, 386)),
    "forest/sawn_log": (EXTERIOR_C, (436, 152, 528, 192)),
    "forest/grave_cross": (EXTERIOR_C, (486, 500, 522, 566)),
    "forest/grave_cross_tied": (EXTERIOR_C, (534, 500, 570, 564)),
    "forest/headstone": (EXTERIOR_C, (584, 508, 616, 562)),
    "forest/headstone_low": (EXTERIOR_C, (538, 594, 568, 624)),
    "rooms/glow_spores": (DUNGEON_D, (240, 530, 334, 620)),
    "cave/mine_cart": (DUNGEON_D, (480, 46, 532, 100)),
    "cave/fallen_beam": (DUNGEON_D, (384, 168, 434, 240)),
    "cave/crystals": (DUNGEON_D, (296, 144, 384, 228)),
    "rooms/barrel_stack": (DUNGEON_D, (628, 536, 768, 618)),
    "crypt/column": (DUNGEON_C, (530, 398, 574, 528)),
    "crypt/column_broken": (DUNGEON_C, (625, 452, 675, 578)),
    "crypt/coffin": (DUNGEON_E, (576, 408, 626, 510)),
    "crypt/coffin_open": (DUNGEON_E, (0, 314, 96, 368)),
    "crypt/coffin_broken": (DUNGEON_E, (66, 452, 226, 522)),
    "crypt/urns": (DUNGEON_E, (98, 24, 192, 92)),
    "crypt/bone_shelf": (DUNGEON_E, (48, 528, 96, 648)),
    "crypt/statue_left": (DUNGEON_C, (672, 640, 720, 765)),
    "crypt/statue_right": (DUNGEON_C, (720, 640, 768, 765)),
    "crypt/coffin_great": (DUNGEON_E, (192, 312, 288, 361)),
    "cave/bridge_post": (DUNGEON_C, (30, 194, 47, 240)),
    "trees/swamp_willow": (SWAMP_D, (102, 288, 290, 528)),
    "trees/swamp_willow_old": (SWAMP_D, (528, 6, 760, 314)),
    "trees/swamp_dead_a": (SWAMP_D, (34, 78, 224, 288)),
    "trees/swamp_dead_b": (SWAMP_D, (22, 576, 184, 768)),
    "trees/swamp_broken": (SWAMP_D, (2, 438, 72, 552)),
    "swamp/stump": (SWAMP_D, (8, 298, 98, 414)),
    "swamp/stump_low": (SWAMP_D, (682, 384, 756, 470)),
    "swamp/log": (SWAMP_D, (198, 702, 280, 766)),
    "swamp/log_mossy": (SWAMP_D, (296, 700, 376, 766)),
    "swamp/log_branched": (SWAMP_D, (390, 642, 526, 756)),
    "swamp/fern_a": (SWAMP_D, (384, 578, 432, 620)),
    "swamp/fern_b": (SWAMP_D, (434, 562, 482, 602)),
    "swamp/sprout": (SWAMP_D, (444, 492, 470, 514)),
    "swamp/reed": (SWAMP_D, (490, 14, 508, 40)),
    "swamp/reeds_a": (SWAMP_D, (386, 38, 432, 90)),
    "swamp/reeds_b": (SWAMP_D, (436, 8, 482, 44)),
    "swamp/lilies": (SWAMP_D, (402, 146, 472, 232)),
    "swamp/lily_big": (SWAMP_D, (392, 242, 426, 274)),
    "swamp/shrooms": (SWAMP_D, (288, 344, 336, 382)),
    "swamp/shrooms_grey": (SWAMP_D, (386, 318, 432, 378)),
    "swamp/glow_shroom": (SWAMP_D, (304, 454, 332, 492)),
    "swamp/rock": (SWAMP_C, (0, 610, 47, 660)),
    "swamp/spire": (SWAMP_C, (48, 546, 98, 672)),
    "swamp/rubble": (SWAMP_B, (6, 112, 48, 166)),
    "swamp/block_mossy": (SWAMP_B, (48, 286, 92, 334)),
    "swamp/wall_stub": (SWAMP_B, (192, 268, 288, 336)),
    "swamp/crate": (SWAMP_B, (336, 118, 384, 174)),
    "swamp/barrel": (SWAMP_B, (338, 190, 384, 234)),
    "swamp/statue_knight": (MARSH / "characters/!$Big_swamp_statues.png", (40, 30, 104, 190)),
    "swamp/cauldron": (MARSH / "characters/!Decoration_swamp.png", (0, 418, 48, 482)),
    "swamp/skull_poles": (SWAMP_E, (680, 14, 720, 92)),
    "swamp/skeleton_pole": (SWAMP_E, (720, 100, 768, 186)),
    "swamp/house": (SWAMP_E, (384, 404, 624, 750)),
    "trees/desert_palm_a": (DESERT_E, (0, 60, 146, 284)),
    "trees/desert_palm_b": (DESERT_E, (146, 144, 284, 374)),
    "trees/desert_palm_pair": (DESERT_E, (0, 404, 176, 654)),
    "trees/desert_dry": (DESERT_E, (200, 612, 336, 760)),
    "trees/desert_bare": (DESERT_E, (336, 620, 372, 728)),
    "trees/desert_spire": (DESERT_E, (624, 220, 720, 418)),
    "trees/desert_crag": (DESERT_E, (528, 289, 624, 418)),
    "trees/desert_cactus_a": (DESERT_E, (390, 100, 430, 170)),
    "trees/desert_cactus_b": (DESERT_E, (436, 104, 474, 190)),
    "trees/desert_cactus_c": (DESERT_E, (480, 100, 527, 186)),
    "desert/barrel_cactus": (DESERT_E, (676, 28, 716, 84)),
    "desert/barrel_cactus_low": (DESERT_E, (436, 192, 476, 230)),
    "desert/agave": (DESERT_E, (434, 4, 480, 44)),
    "desert/grass_a": (DESERT_E, (338, 12, 380, 47)),
    "desert/grass_b": (DESERT_E, (294, 74, 336, 122)),
    "desert/grass_c": (DESERT_E, (336, 76, 384, 122)),
    "desert/red_flower": (DESERT_E, (720, 80, 768, 134)),
    "desert/rock_a": (DESERT_E, (672, 458, 720, 502)),
    "desert/rock_b": (DESERT_E, (576, 534, 624, 572)),
    "desert/stone_a": (DESERT_E, (592, 432, 632, 459)),
    "desert/stone_b": (DESERT_E, (606, 458, 634, 480)),
    "desert/palm_stump": (DESERT_E, (298, 242, 326, 326)),
    "desert/bones_a": (DESERT_E, (672, 672, 712, 716)),
    "desert/bones_b": (DESERT_E, (720, 690, 768, 756)),
    "desert/well": (DESERT_C, (384, 378, 480, 476)),
    "desert/jar_red": (DESERT_C, (148, 216, 190, 264)),
    "desert/jar_green": (DESERT_C, (342, 222, 382, 266)),
    "desert/amphora": (DESERT_C, (346, 126, 374, 168)),
    "desert/amphorae": (DESERT_C, (288, 146, 336, 188)),
    "desert/jars": (DESERT_C, (240, 216, 336, 287)),
    "desert/jars_low": (DESERT_C, (192, 320, 236, 384)),
    "desert/crate_oranges": (DESERT_C, (200, 462, 236, 510)),
    "desert/crate_melons": (DESERT_C, (248, 510, 284, 558)),
    "desert/crate_cloth": (DESERT_C, (292, 510, 328, 558)),
    "desert/barrel": (DESERT_C, (676, 310, 716, 366)),
    "desert/cart": (DESERT_C, (480, 300, 575, 384)),
    "desert/hay_cart": (DESERT_C, (480, 392, 552, 480)),
    "desert/obelisk": (DESERT_D, (336, 72, 384, 240)),
    "tomb/column_sand": (PALACE_E, (0, 192, 48, 360)),
    "tomb/column_teal": (PALACE_E, (192, 192, 240, 360)),
    "tomb/column_blue": (PALACE_E, (240, 192, 288, 360)),
    "tomb/throne_snake": (PALACE_E, (556, 14, 646, 140)),
    "tomb/throne_sun": (PALACE_E, (414, 20, 500, 140)),
    "tomb/basin_teal": (PALACE_E, (480, 288, 530, 408)),
    "tomb/king_seated": (DESERT_STATUE, (288, 480, 432, 720)),
    "tomb/guard_left": (DESERT_STATUE, (0, 0, 144, 240)),
    "tomb/guard_right": (DESERT_STATUE, (144, 0, 288, 240)),
    "tomb/guard_broken": (DESERT_STATUE, (288, 0, 432, 240)),
    "tomb/gold_guard_left": (DESERT_STATUE, (0, 480, 144, 720)),
    "tomb/gold_guard_right": (DESERT_STATUE, (144, 480, 288, 720)),
    "tomb/lion_guard": (DESERT_STATUE_2, (0, 0, 144, 240)),
    "tomb/lion_guard_dark": (DESERT_STATUE_2, (0, 240, 144, 480)),
    "tomb/coffin_gold": (PALACE_D, (386, 398, 432, 508)),
    "tomb/coffin_stone": (PALACE_D, (432, 398, 480, 508)),
    "tomb/gold_jar": (PALACE_D, (340, 238, 378, 280)),
    "tomb/gold_jars": (PALACE_D, (336, 320, 384, 380)),
    "tomb/jar_broken": (PALACE_D, (4, 318, 46, 362)),
}

# Lines a pixel wide break up under a one-connected test, so a web keeps everything in its box.
WHOLE_BOX = {"rooms/glow_spores", "rooms/web", "rooms/web_tuft", "rooms/web_strand", "rooms/sacks", "rooms/refuse_crate", "crypt/coffin_broken", "crypt/urns",
             "desert/amphorae", "desert/jars", "tomb/gold_jars", "desert/bones_a", "desert/bones_b", "swamp/reeds_a", "swamp/reeds_b", "swamp/lilies", "swamp/shrooms", "swamp/shrooms_grey", "swamp/glow_shroom", "swamp/skull_poles"}

# The webs are drawn for a dark wall, and the crypt props for a darker floor. Lifted, they show on a lit floor.
LIFT = {"rooms/web": 1.55, "rooms/web_tuft": 1.55, "rooms/web_strand": 1.55, "crypt/column": 1.35, "crypt/column_broken": 1.35,
        "crypt/coffin": 1.35, "crypt/coffin_open": 1.35, "crypt/coffin_broken": 1.35, "crypt/bone_shelf": 1.25,
        "crypt/statue_left": 1.4, "crypt/statue_right": 1.4, "crypt/coffin_great": 1.35}


def largest_shape(image: Image.Image) -> Image.Image:
    """The biggest group of touching opaque pixels, cropped to its own box."""
    pixels = np.array(image)
    solid = pixels[:, :, 3] >= 128
    label = np.zeros(solid.shape, int)
    best, best_count, current = 0, 0, 0
    for start in zip(*np.nonzero(solid)):
        if label[start]:
            continue
        current += 1
        stack, count = [start], 0
        label[start] = current
        while stack:
            y, x = stack.pop()
            count += 1
            for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                if 0 <= ny < solid.shape[0] and 0 <= nx < solid.shape[1] and solid[ny, nx] and not label[ny, nx]:
                    label[ny, nx] = current
                    stack.append((ny, nx))
        if count > best_count:
            best, best_count = current, count
    pixels[label != best] = 0
    out = Image.fromarray(pixels)
    return out.crop(out.getbbox())


def crop(name: str, sheet: pathlib.Path, box) -> Image.Image:
    image = Image.open(sheet).convert("RGBA").crop(box)
    if name in WHOLE_BOX:
        # The swamp sheets paint soft shadows, which a cut-out sprite can't show.
        solid = 200 if name.startswith(("swamp/", "desert/", "tomb/")) else 90
        image.putalpha(image.getchannel("A").point(lambda a: 255 if a >= solid else 0))
        image = image.crop(image.getbbox())
    else:
        if name.startswith(("desert/", "tomb/", "trees/desert")):  # and so do the desert sheets
            image.putalpha(image.getchannel("A").point(lambda a: 255 if a >= 200 else 0))
        image = largest_shape(image)
    if name in LIFT:
        r, g, b, a = image.split()
        r, g, b = (c.point(lambda v: min(255, int(v * LIFT[name]))) for c in (r, g, b))
        image = Image.merge("RGBA", (r, g, b, a))
    # One clear pixel round the art, so filtering never meets an edge.
    padded = Image.new("RGBA", (image.width + 2, image.height + 1))
    padded.paste(image, (1, 1))
    return padded


def reed_bed() -> Image.Image:
    """A dense stand of reeds, put together from the pack's loose ones."""
    reeds = [crop(f"swamp/reeds_{s}", *PROPS[f"swamp/reeds_{s}"]) for s in "ab"]
    bed = Image.new("RGBA", (62, 66))
    for i, (x, y) in enumerate(((6, 0), (24, 4), (0, 12), (16, 10), (30, 14), (8, 26), (22, 28))):
        tuft = reeds[i % 2]
        bed.alpha_composite(tuft, (min(x, bed.width - tuft.width), min(y, bed.height - tuft.height)))
    return bed.crop(bed.getbbox())


def reed_wall() -> Image.Image:
    """A clump of tall reeds: the pack's single reed with a longer stem, many times over, among long blades in its own greens."""
    reed = crop("swamp/reed", *PROPS["swamp/reed"])
    head, stem, foot = reed.crop((0, 0, 16, 14)), reed.crop((0, 14, 16, 15)), reed.crop((0, 14, 16, 23))
    greens = [(34, 55, 27, 255), (46, 70, 35, 255), (40, 76, 41, 255), (62, 99, 55, 255), (98, 143, 92, 255)]
    rng = random.Random(5)
    out = Image.new("RGBA", (72, 96))
    for i in range(16):  # back to front
        base = 78 + i
        for _ in range(7):
            x, bend, height, colour = rng.uniform(8, 64), rng.uniform(-9, 9), rng.randint(34, 66), greens[min(4, rng.randint(0, 2) + i // 6)]
            for k in range(height):
                at = int(x + bend * (k / height) ** 2)
                for w in range(2 if k < height * 0.6 else 1):
                    out.putpixel((max(0, min(71, at + w)), base - k), colour)
        if i % 3 != 2:
            length, x = rng.randint(28, 50) - i, rng.randint(0, 56)
            top = base - length - 22
            piece = Image.new("RGBA", (16, length + 23))
            piece.paste(head, (0, 0))
            for k in range(length):
                piece.paste(stem, (0, 14 + k))
            piece.paste(foot, (0, 14 + length))
            out.alpha_composite(piece, (x, max(0, top)))
    return out.crop(out.getbbox())


def bone_heap(seed: int) -> Image.Image:
    """A mound of the dungeon sheet's loose bones and skulls, dark at the back and light on top."""
    sheet = Image.open(DUNGEON_E).convert("RGBA")
    pieces = [largest_shape(sheet.crop(box)) for box in ((538, 100, 566, 124), (502, 118, 522, 144), (588, 122, 610, 146), (602, 182, 620, 208),
        (683, 186, 708, 208), (530, 16, 576, 80), (508, 48, 528, 64), (624, 108, 656, 134), (482, 196, 528, 236))]
    rng = random.Random(seed)
    out = Image.new("RGBA", (76, 52))
    for i in range(46):  # back to front, the mound highest in its middle
        t = i / 45
        x = rng.gauss(38, 15)
        y = 12 + 34 * t - 14 * max(0.0, 1 - abs(x - 38) / 26) * (1 - 0.5 * t)
        piece = rng.choice(pieces if i % 3 else pieces[:5])
        piece = piece.transpose(rng.choice((Image.Transpose.FLIP_LEFT_RIGHT, Image.Transpose.ROTATE_90, Image.Transpose.ROTATE_270)))
        if max(piece.size) > 34:
            piece = piece.crop((0, 0, min(34, piece.width), min(24, piece.height)))
        shade = 0.75 + 0.45 * t
        r, g, b, a = piece.split()
        piece = Image.merge("RGBA", (*(c.point(lambda v, warm=warm: min(255, int(v * shade * warm))) for c, warm in zip((r, g, b), (1.12, 1.0, 1.05))), a.point(lambda v: 255 if v >= 128 else 0)))
        px, py = int(x - piece.width / 2), int(y - piece.height / 2)
        if 0 <= px <= out.width - piece.width and 0 <= py <= out.height - piece.height:
            out.alpha_composite(piece, (px, py))
    return out.crop(out.getbbox())


def mausoleum() -> Image.Image:
    """A small stone tomb: the pack's slate gable and cathedral door on a front of its grey blocks."""
    roof = Image.open(EXTERIOR / "tilesets/Fantasy_Roofs.png").convert("RGBA").crop((410, 384, 646, 606))
    roof.putalpha(roof.getchannel("A").point(lambda a: 255 if a >= 200 else 0))
    corners = np.array(roof)  # two scraps of other roofs lie in the top corners
    corners[:97, :22] = 0
    corners[:97, -22:] = 0
    roof = largest_shape(Image.fromarray(corners))
    door = largest_shape(Image.open(EXTERIOR / "characters/!$Gate_Cathedral1.png").convert("RGBA").crop((0, 0, 144, 192)))
    block = Image.open(EXTERIOR / "tilesets/Fantasy_Outside_B.png").convert("RGBA").crop((576, 192, 624, 240)).convert("RGB")
    plain = Image.open(EXTERIOR / "tilesets/Fantasy_Outside_B.png").convert("RGBA").crop((528, 216, 576, 264)).convert("RGB")
    width, height = roof.width, 250
    out = Image.new("RGBA", (width, height))
    left, right, eaves = 26, width - 26, 96
    for y in range(height - 48, -48, -48):
        for x in range(left, right, 48):
            out.paste(plain, (x, y))
    pixels = np.array(out)
    ridge = width / 2
    for x in range(width):  # the gable under the roof
        top = int(24 + abs(x - ridge) * 0.95)
        pixels[: min(height, top), x] = 0
        if not left <= x < right:
            pixels[:, x] = 0
    shade = np.clip(np.linspace(0.62, 0.95, height), 0, 1)[:, None, None]
    pixels[:, :, :3] = (pixels[:, :, :3] * shade).astype(np.uint8)
    for x in (left, left + 1, right - 1, right - 2):
        pixels[:, x, :3] = (pixels[:, x, :3] * 0.55).astype(np.uint8)
    out = Image.fromarray(pixels)
    out.alpha_composite(door, ((width - door.width) // 2, height - door.height))
    out.alpha_composite(roof, (0, 0))
    return out.crop(out.getbbox())


def open_sky(clear: np.ndarray, colours, hills) -> Image.Image:
    """What shows through an opening: clear marks its pixels. Sky above two rows of hills, fading out at the foot
    where the ground outside takes over."""
    height, width = clear.shape
    out = np.zeros((height, width, 4))
    first = int(np.nonzero(clear.any(axis=1))[0][0])
    tall = height - first
    top, low = (np.array(c, float) for c in colours)
    for y in range(first, height):
        out[y, :, :3] = top + (low - top) * min(1.0, (y - first) / (tall * 0.6))
    for k, (colour, share, wave) in enumerate(hills):
        for x in range(width):
            crest = height - int(tall * share + 7 * np.sin(x / wave + k * 2) + 4 * np.sin(x / wave * 2.3 + 1))
            out[max(first, crest):, x, :3] = np.array(colour) + (10 if (x // 3) % 2 and k else 0)
            out[max(first, crest) : crest + 2, x, :3] = np.array(colour) + 16
    fade = np.clip((height - 1 - np.arange(height)) / 26, 0, 1)[:, None]
    out[:, :, 3] = 255 * clear * fade
    return Image.fromarray(out.clip(0, 255).astype(np.uint8))


def tomb_gate() -> tuple[Image.Image, Image.Image]:
    """The gate of a pyramid from inside, 14 m by a little over 4 m: sandstone round an opening that narrows upward, and the desert beyond it."""
    width, height, middle = 672, 200, 336
    blocks = Image.open(WALLS["tomb/block_side"][0]).convert("RGBA").crop(WALLS["tomb/block_side"][1])
    frieze = Image.open(WALLS["tomb/frieze"][0]).convert("RGBA").crop(WALLS["tomb/frieze"][1])
    wall = Image.new("RGBA", (width, height))
    for x in range(0, width, 48):
        for y in range(0, height, 48):
            wall.paste(frieze if y == 0 else blocks, (x, y))
    pixels = np.array(wall)
    ys, xs = np.mgrid[0:height, 0:width]
    top = 68
    half = 160 + (ys - top) * 0.62
    off = np.abs(xs - middle)
    clear = (ys >= top) & (off < half)
    frame = (ys >= top - 20) & (off < half + 24) & ~clear
    pixels[frame, :3] = (226, 192, 132)
    pixels[frame & ((off > half + 21) | (ys < top - 17)), :3] = (122, 84, 50)
    pixels[frame & (off < half + 4) & (ys >= top - 3), :3] = (150, 108, 66)
    for y in range(top + 30, height, 34):  # joints in the frame
        pixels[y, :, :3] = np.where(frame[y][:, None], (168, 128, 80), pixels[y, :, :3])
    pixels[clear] = 0
    return Image.fromarray(pixels), open_sky(clear, ((104, 158, 204), (236, 224, 188)), (((214, 184, 132), 0.42, 61.0), ((196, 162, 108), 0.24, 38.0)))


def market_stall(cloth, table, drape=None) -> Image.Image:
    """The desert sheet's awning in one colour, with a table of goods under it."""
    sheet = Image.open(DESERT_C).convert("RGBA")
    awning = np.array(sheet.crop((592, 0, 752, 192)))
    awning[awning[:, :, 3] < 200] = 0
    tone = np.array(cloth) / 160.0
    cloth_area = awning[:132, :, :3].astype(float) * tone
    awning[:132, :, :3] = cloth_area.clip(0, 255).astype(np.uint8)
    awning[awning[:, :, 3] == 0] = 0
    out = Image.new("RGBA", (160, 192))
    goods = sheet.crop(table)
    goods.putalpha(goods.getchannel("A").point(lambda a: 255 if a >= 200 else 0))
    out.alpha_composite(goods, ((160 - goods.width) // 2, 184 - goods.height))
    out.alpha_composite(Image.fromarray(awning))
    if drape:
        cover = sheet.crop(drape)
        cover.putalpha(cover.getchannel("A").point(lambda a: 255 if a >= 200 else 0))
        out.alpha_composite(cover, (0, 0))
    return out.crop(out.getbbox())


def log_bark() -> Image.Image:
    """The skin of one bridge log, 128 wide round it and 512 long, over its two cut ends. A strip of old snow lies along the top."""
    rng = random.Random(8)
    bark = [(84, 60, 42), (108, 78, 54), (128, 96, 66), (150, 116, 82), (56, 40, 30)]
    snow = [(206, 216, 226), (226, 233, 240), (184, 198, 212)]
    out = Image.new("RGB", (128, 1024), bark[1])
    for _ in range(1500):  # long cracks and ridges
        x, y, length, tone = rng.randrange(128), rng.randrange(512), rng.randint(10, 46), rng.choice(bark)
        for k in range(length):
            out.putpixel((x, (y + k) % 512), tone)
            if tone == bark[4] and k % 7 == 3:
                x = (x + rng.choice((-1, 1))) % 128
    left, right = 24.0, 40.0
    for y in range(512):
        left, right = min(30, max(14, left + rng.uniform(-1.6, 1.6))), min(50, max(34, right + rng.uniform(-1.6, 1.6)))
        gap = (y // 32) % 8 in (2, 3, 6)
        for x in range(int(left), int(right)):
            if not gap:
                out.putpixel((x, y), snow[2] if x in (int(left), int(right) - 1) else snow[rng.random() < 0.7])
    for y in range(512, 1024):
        for x in range(128):
            u, v = (x % 64 - 31.5) / 32, ((y - 512) / 512 - 0.5) * 2
            r = (u * u + v * v) ** 0.5
            out.putpixel((x, y), bark[0] if r > 0.86 else (176, 138, 92) if int(r * 11) % 2 else (150, 114, 74))
    return out


def mouth_arch() -> tuple[Image.Image, Image.Image]:
    """The rock round the mouth of a cave, seen from inside: 15 m by 5 m, the outer edges fading into the dark, and the day beyond it."""
    width, height, middle = 720, 240, 345
    rng = random.Random(11)
    wall = Image.open(DUNGEON / "Fantasy_Dungeon_A4.png").convert("RGBA").crop((24, 168, 72, 216))
    rock = Image.new("RGBA", (width, height))
    for x in range(0, width, 48):
        for y in range(0, height, 48):
            rock.paste(wall, (x, y))
    pixels = np.array(rock)
    # The edge moves in steps, as broken rock does.
    edge, jag = [], 0
    for x in range(width):
        if x % 9 == 0 or rng.random() < 0.08:
            jag = rng.randint(-7, 8)
        u = min(1.0, abs(x - middle) / 250)
        edge.append(height - int(max(0.0, 128 * (1 - u ** 2.6) ** 0.5 + (jag if u < 0.97 else 0))))
    for x, top in enumerate(edge):
        if top >= height - 2:
            continue
        pixels[top:, x] = 0
        for k in range(26):  # the underside turns away from the light inside, with a rim of day along its lip
            if 0 <= top - 1 - k < height:
                at = pixels[top - 1 - k, x]
                at[:3] = (at[:3] * (0.45 + 0.55 * k / 26) + (np.array((86, 98, 104)) if k < 2 else 0)).clip(0, 255).astype(np.uint8)
    ys, _ = np.mgrid[0:height, 0:width]
    clear = ys >= np.array([top - 3 if top < height - 2 else height for top in edge])[None, :]
    day = open_sky(clear, ((108, 160, 214), (232, 238, 230)), (((128, 158, 138), 0.4, 57.0), ((96, 134, 78), 0.22, 33.0)))
    rock = Image.fromarray(pixels)
    stones = [crop(f"cave/{n}", *PROPS[f"cave/{n}"]) for n in ("boulder_a", "boulder_b", "rock_heap", "spire_a", "spire_b", "spire_c")]
    for x in range(110, 575):  # stones that hang down from the lip
        if rng.random() < 0.055:
            spire = rng.choice(stones[3:]).transpose(Image.Transpose.FLIP_TOP_BOTTOM)
            size = rng.uniform(0.35, 0.8) * (0.6 + 0.5 * abs(x - middle) / 270)
            spire = spire.resize((max(6, int(spire.width * size)), max(10, int(spire.height * size))), Image.Resampling.NEAREST)
            r, g, b, a = spire.split()
            spire = Image.merge("RGBA", (*(c.point(lambda v: int(v * 0.7)) for c in (r, g, b)), a))
            rock.alpha_composite(spire, (x - spire.width // 2, max(0, edge[x] - 9)))
    for x, s in ((92, 1.5), (124, 0.9), (70, 1.2), (150, 0.6), (640, 1.8), (606, 1.7), (578, 1.2), (552, 0.6)):  # fallen rock at both feet
        stone = stones[rng.randint(0, 2)]
        stone = stone.resize((int(stone.width * s), int(stone.height * s)), Image.Resampling.NEAREST)
        rock.alpha_composite(stone, (x - stone.width // 2, height - stone.height))
    pixels = np.array(rock).astype(float)
    ys, xs = np.mgrid[0:height, 0:width]
    fade = np.clip((ys - 4) / 90, 0, 1) * np.clip(np.minimum(xs, width - 1 - xs) / 60, 0, 1)
    pixels[:, :, 3] *= fade
    return Image.fromarray(pixels.astype(np.uint8)), day


def grate_light() -> Image.Image:
    """The light that falls through a street grate, for a spot light to throw on the floor."""
    out = Image.new("L", (128, 128))
    for y in range(128):
        for x in range(128):
            bar = (x - 24) % 16 < 4 or (y - 24) % 27 < 5
            out.putpixel((x, y), 0 if not (24 <= x < 104 and 24 <= y < 104) else 60 if bar else 255)
    return out.filter(ImageFilter.GaussianBlur(1.6)).convert("RGB")


def save(image: Image.Image, root: pathlib.Path, name: str) -> None:
    path = root / f"{name}.png"
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path)


def main() -> None:
    for name, (source, target, spread, copies) in FIELDS.items():
        side = FIELD_PX // copies
        piece = Image.open(source).convert("RGB").resize((side, side), Image.LANCZOS)
        field = Image.new("RGB", (FIELD_PX, FIELD_PX))
        for i in range(copies * copies):
            field.paste(piece, (i % copies * side, i // copies * side))
        save(recolour(field, target, spread), TEXTURES, name)
    for name, (sheet, box) in WALLS.items():
        save(Image.open(sheet).convert("RGB").crop(box), TEXTURES, name)
    for name, (sheet, box) in PROPS.items():
        save(crop(name, sheet, box), DECOR, name)
    save(reed_bed(), DECOR, "swamp/reed_bed")
    save(reed_wall(), DECOR, "swamp/reed_wall")
    for i, letter in enumerate("abc"):
        save(bone_heap(i + 3), DECOR, f"crypt/bone_heap_{letter}")
    save(mausoleum(), DECOR, "forest/mausoleum")
    for theme, (stone, day) in (("cave/mouth", mouth_arch()), ("tomb/gate", tomb_gate())):
        save(stone, DECOR, f"{theme}_arch")
        save(day, DECOR, f"{theme}_sky")
    for i, stall in enumerate((((196, 84, 58), (600, 545, 694, 576), (592, 192, 752, 240)), ((92, 140, 164), (592, 584, 694, 624), None),
            ((204, 160, 84), (600, 482, 694, 528), None), ((116, 146, 92), (600, 630, 694, 696), (592, 240, 752, 288)))):
        save(market_stall(*stall), DECOR, f"desert/stall_{'abcd'[i]}")
    save(log_bark(), TEXTURES, "snow/log")
    save(grate_light(), DECOR, "rooms/grate_light")
    deck = Image.open(TEXTURES / "gs/wood_deck.png").convert("RGB")
    save(recolour(deck, (106, 94, 68), 15), TEXTURES, "swamp/deck")
    print(f"wrote {len(FIELDS) + len(WALLS) + 2} textures and {len(PROPS) + 15} sprites")


if __name__ == "__main__":
    main()
