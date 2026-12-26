"""Paint the atlas and palettes of the rooms' own stones and oasis plants.

    python tools/art/scenery/draw_scenery_atlas.py
    python tools/art/scenery/draw_room_nature.py
    Godot --headless --path . -s tools/art/scenery/build_room_nature.gd
    Godot --headless --path . -s tools/art/scenery/build_room_trees.gd

The stone and moss come from atlas.png, so these stones match the outside maps. The frond and petal are painted here.
Nothing here reads a sprite. The atlas holds ramp steps and ramp rows, as draw_scenery_atlas.py explains.
"""
import math
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parent
LEAF, NEEDLE, BARK = 0, 1, 2
STONE, GRASS, PETAL, MOSS = 3, 4, 6, 7
THREAD, GLOW = 9, 10
FROND = (0, 160, 16, 48)
RED_PETAL = (16, 160, 16, 32)
THREAD_AT = (32, 160, 8, 8)
GLOW_CAP = (40, 160, 24, 24)
GLOW_STEM = (64, 160, 8, 24)
FRESH_SNOW = (64, 192, 64, 64)

# Snow leaf cards: the leaves of atlas.png in the snow ramp.
SNOW_LEAF = {(0, 0): (128, 128), (64, 0): (192, 128)}
SNOW = "809fa2 9ab6b5 b1cbc7 c5dbd4 d3e6dd dfeee5 ebf5ed f8fcf7"

PALETTES = {
    "snowstone": {
        STONE: "2a3a42 384c54 486068 5a747c 6e8a90 849ea2 9cb2b4 b4c6c8",
        MOSS: SNOW,
    },
    "snowtree": {
        LEAF: "0c2238 123048 1a4058 225068 2e647a 40788c 5890a0 78a8b4",
        NEEDLE: "0a1c30 0e2a40 143a50 1a4a60 245c72 326e84 488698 68a0ae",
        BARK: "1c2024 282c2e 363a38 464842 56564c 686658 7e7a68 989280",
        MOSS: SNOW,
    },
    "deadwood": {
        BARK: "241a1c 33241f 443026 563c2e 684a38 7a5844 8e6a52 a68066",
        MOSS: "24361c 30481f 3f5c28 507232 62883c 789c4a 92b260 aec87e",
    },
    "swampwood": {
        BARK: "181c14 23291a 303820 3f4828 505a32 636c3e 78804c 90965e",
        MOSS: "1e2e18 293e1c 365022 446229 547532 66883e 7c9c4e 96b062",
    },
    "drywood": {
        LEAF: "5a4420 6e5426 84682e 9a7e38 b09444 c4aa54 d6c06c e8d68c",
        BARK: "3a2a26 4c3830 5e483c 725a4a 866c58 9a7f68 ae947a c2aa90",
    },
    "desert": {
        STONE: "362e24 4a4032 5e5240 72644e 867760 9a8b72 ae9f86 c4b69c",
        MOSS: "564a38 685a46 7c6e56 908168 a4947a b6a68c c8b9a0 dacdb6",
        GRASS: "163a22 1f4c28 2a6230 377a38 489240 5caa4a 76c058 98d672",
        PETAL: "5a1424 7c1e28 a02c2c c2402c dc5a30 ee7a3c f89e58 ffc888",
    },
    # The shader cools what a model gives off, so the glow is warmer here than it looks in a room.
    "glow": {
        THREAD: "5a6a74 6c7e88 80929c 93a6b0 a6bac2 b8cbd2 cadade dcebee",
        GLOW: "10281e 183f28 225a30 2f7a3a 479a48 66b45c 84ca72 a0dc88",
    },
    "glow_cave": {
        GLOW: "0c2c22 12442c 1a643a 268644 38a84c 50c856 6ae262 90f27c",
    },
    "swampstone": {
        STONE: "1e2a20 2a3a2a 384a36 475c42 57704e 68825c 7d9670 96ac88",
        MOSS: "24361c 30481f 3f5c28 507232 62883c 789c4a 92b260 aec87e",
        GRASS: "1a3a24 224c2c 2c6034 38763e 488c4a 5ca25a 78b872 98cc90",
    },
}


def put(px, x, y, step, row):
    px[x, y] = (max(0, min(7, round(step))) * 32, row * 16, 0, 255)


def main():
    img = Image.open(HERE / "atlas.png").convert("RGBA")
    px = img.load()
    x0, y0, w, h = FROND
    for y in range(h):
        t = y / (h - 1)  # 0 at the tip
        for x in range(w):
            side = abs(x - 7.5) / 7.5
            step = 5.6 - 3.4 * t ** 1.4 - (1.2 if x > 7 else 0)
            if x in (7, 8):
                step += 1.1
            elif (y + int(side * 9)) % 7 == 0:
                step -= 1
            if side > 0.85:
                step -= 1
            put(px, x0 + x, y0 + y, step, GRASS)
    x0, y0, w, h = RED_PETAL
    for y in range(h):
        t = y / (h - 1)
        for x in range(w):
            side = abs(x - 7.5) / 7.5
            step = 6 - 3.6 * t ** 1.6 - (0.9 if x > 7 else 0) + (0.6 if side < 0.3 and t < 0.7 else 0)
            if side > 0.85:
                step -= 1.2
            if (x * 5 + y * 3) % 13 == 0 and t > 0.35:
                step -= 1
            put(px, x0 + x, y0 + y, step, PETAL)
    x0, y0, w, h = THREAD_AT
    for y in range(h):
        for x in range(w):
            put(px, x0 + x, y0 + y, 5 + (x + y) % 3 * 0.6, THREAD)
    x0, y0, w, h = GLOW_CAP
    for y in range(h):
        for x in range(w):
            put(px, x0 + x, y0 + y, 6.6 - 1.8 * (y / (h - 1)) ** 2 - (1 if (x % 6 == 0 and y > 8) else 0), GLOW)
    x0, y0, w, h = GLOW_STEM
    for y in range(h):
        for x in range(w):
            put(px, x0 + x, y0 + y, 3.4 - 2.8 * y / (h - 1), GLOW)
    x0, y0, w, h = FRESH_SNOW
    for y in range(h):
        for x in range(w):
            wave = math.sin((x + 5 * math.sin(y / 32 * math.pi)) / 16 * math.pi) + math.sin((y * 2 + x) / 32 * math.pi)
            put(px, x0 + x, y0 + y, 6.2 + (0.6 if wave > 1.1 else 0) - (1 if (x * 7 + y * 13) % 97 == 0 else 0), MOSS)
    for (sx, sy), (tx, ty) in SNOW_LEAF.items():
        for y in range(64):
            for x in range(64):
                r, _, _, a = px[sx + x, sy + y]
                if a:
                    put(px, tx + x, ty + y, 2.4 + r / 32 * 0.75, MOSS)
    img.save(HERE / "rooms_nature_atlas.png")
    base = Image.open(HERE / "palette_summer.png").convert("RGB")
    for name, rows in PALETTES.items():
        pal = base.copy()
        for row, text in rows.items():
            for i, c in enumerate(text.split()):
                pal.putpixel((i, row), tuple(int(c[k:k + 2], 16) for k in (0, 2, 4)))
        pal.save(HERE / f"palette_rooms_{name}.png")
    print("ok")


main()
