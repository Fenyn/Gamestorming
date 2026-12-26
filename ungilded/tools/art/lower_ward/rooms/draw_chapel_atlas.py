"""The old chapel's own atlas: the rooms' atlas, with the king's stone, cloth and the Aveline statue's stone in its empty part.

    python tools/art/lower_ward/rooms/draw_chapel_atlas.py

Drawn here, each from its own short list of colours: king_wall, the king's stone in thinner courses; limewash, the old white on the walls; glass_a and glass_b, panes of old
coloured glass in lead, with no picture in them; runner, the worn cloth down the aisle; altar, the cloth on her table. Writes chapel_atlas.png, chapel_regions.json and
chapel_light.png, the colours that glass_a lays on the floor.
"""
import json
import math
import random
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parent
WARD = HERE.parent
STATUE = HERE.parents[3] / "assets/models/props/save_statue.png"
TAKE = {
    "timber": ["king", "king_trim", "king_foot", "lit_arch_a", "linen"],
    "household": ["wicker", "wicker_in", "cord", "linen_dark", "shirt", "sacking", "wool_brown", "ticking", "clay", "herb", "herb_red", "crust", "green_glaze", "steel", "mend"],
}
NAME = {("timber", "linen"): "fine", ("household", "clay"): "pot"}
out = Image.open(HERE / "atlas.png").convert("RGBA")
regions = json.loads((HERE / "regions.json").read_text())
kits = {k: (Image.open(WARD / k / "atlas.png").convert("RGBA"), json.loads((WARD / k / "regions.json").read_text())) for k in TAKE}
parts = [(NAME.get((k, n), n), kits[k][0], kits[k][1][n]) for k, names in TAKE.items() for n in names]
figure = Image.open(STATUE).convert("RGBA")
parts += [("fig_" + n, figure, r) for n, r in {"robe": [0, 0, 64, 64], "veil": [64, 0, 64, 32], "face": [64, 32, 32, 32], "sun": [96, 32, 32, 32], "plinth": [0, 64, 64, 32]}.items()]
# Tall pieces first, so they pack.
x, y, tall = 64, 256, 64
for name, pic, (a, b, w, h) in sorted(parts, key=lambda p: -p[2][3]):
    if x + w > 512: x, y, tall = 0, y + tall, 0
    out.paste(pic.crop((a, b, a + w, b + h)), (x, y))
    regions[name] = [x, y, w, h]
    x, tall = x + w, max(tall, h)
assert y + tall <= 512, y + tall
foot = y + tall
# The king's stone cut for a room: 2 by 1 m, three courses, nine stones, no two alike.
INK, SHADE, STONE, LIGHT, DEEP = [tuple(bytes.fromhex(c)) + (255,) for c in ("1d1c1b", "383634", "45423e", "514d48", "2a2826")]
dice = random.Random(4)
kw = Image.new("RGBA", (128, 64), INK)
top = 0
for tall, first, wide in ((22, 6, (46, 38, 44)), (21, 27, (36, 50, 42)), (21, 14, (44, 34, 50))):
    left = first
    for w in wide:
        body = dice.choice([STONE, STONE, STONE, SHADE])
        worn = [(dice.randrange(w), dice.randrange(tall), dice.randint(4, 9), dice.randint(2, 4)) for _ in range(3)]
        for v in range(tall - 1):
            for u in range(w - 1):
                if (u in (0, w - 2)) and (v in (0, tall - 2)): continue
                c = body
                if any(((u - a) / p) ** 2 + ((v - b) / q) ** 2 < 1 for a, b, p, q in worn): c = SHADE if body == STONE else DEEP
                if v == tall - 2 or u == w - 2: c = SHADE if body == STONE else DEEP
                if v == 0 and u % 13 < 9: c = LIGHT if body == STONE else STONE
                kw.putpixel(((left + u) % 128, top + v), c)
        left += w
    top += tall
out.paste(kw, (0, foot))
regions["king_wall"] = [0, foot, 128, 64]
assert set(kw.getdata()) <= {INK, SHADE, STONE, LIGHT, DEEP} and foot + 64 <= 512


def hexes(text): return [tuple(bytes.fromhex(c)) + (255,) for c in text.split()]


def lay(name, pic, at, colours):
    assert set(pic.getdata()) <= set(colours), name
    x, y = at
    assert not any(a < x + pic.width and x < a + c and b < y + pic.height and y < b + d for a, b, c, d in regions.values()), name
    out.paste(pic, at)
    regions[name] = [x, y, pic.width, pic.height]


# Old white on a wall: brushed flat, yellowed in clouds, fine cracks, a few chips down to the stone.
WASH = hexes("868070 827c6c 7b7565 6a6558 4b4841")
wash = Image.new("RGBA", (64, 64), WASH[1])
spots = [(dice.randrange(64), dice.randrange(64), dice.randint(6, 15), dice.randint(3, 7), c) for c in (WASH[0], WASH[2], WASH[0], WASH[2], WASH[1], WASH[2]) for _ in range(2)]
for v in range(64):
    for u in range(64):
        for a, b, p, q, c in spots:
            du, dv = (u - a + 32) % 64 - 32, (v - b + 32) % 64 - 32
            if (du / p) ** 2 + (dv / q) ** 2 < 1: wash.putpixel((u, v), c)
for u, v, n in ((8, 12, 9), (40, 30, 12), (22, 50, 8)):
    for _ in range(n):
        wash.putpixel((u % 64, v % 64), WASH[3]); v += 1; u += dice.choice((-1, 0, 0, 1))
for u, v, w in ((50, 9, 4), (14, 34, 3), (33, 57, 5)):
    for k in range(w):
        wash.putpixel((u + k, v), WASH[4])
        if 0 < k < w - 1: wash.putpixel((u + k, v + 1), WASH[4])
lay("limewash", wash, (256, 384), WASH)

# Coloured glass, 40 x 96: a border of short panes and diamonds inside. b has lost some, and somebody filled those with board.
GLASS = hexes("17161c 31467c 4f709f 80313a a5504a ab7a39 cbab62 446852 97a5a2 2b2622 3a322a 7d6e58 6a5d4a 5b5d5c")
LEAD, BLUE, SKY, RED, ROSE, AMBER, GOLD, GREEN, PALE, GAP, BOARD, RAG, RAG_FOLD, DIRT = GLASS
def glass(lost, rags=()):
    pic = Image.new("RGBA", (40, 96), LEAD)
    pick = random.Random(11)
    for v in range(96):
        for u in range(40):
            edge = min(u, 39 - u)
            if edge < 6:
                if edge in (0, 5) or v % 12 == 0: continue
                c = [RED, BLUE, AMBER, BLUE][(v // 12 + (u > 20)) % 4]
                if v % 12 < 3: c = {RED: ROSE, BLUE: SKY, AMBER: GOLD}[c]
                cell = (v // 12, u > 20, 9)
            else:
                a, b = u - 20 + (v - 48) * 0.58, u - 20 - (v - 48) * 0.58
                i, j = math.floor(a / 10), math.floor(b / 10)
                if a - i * 10 < 1.1 or b - j * 10 < 1.1: continue
                c = [PALE, SKY, GOLD, BLUE, ROSE, PALE, GREEN][(i * 3 + j * 5) % 7]
                cell = (i, j, 0)
            if cell in lost: c = GAP if (v // 5) % 2 else BOARD
            elif cell in rags: c = RAG_FOLD if (u + v // 2) % 4 == 0 else RAG
            # Dirt lies thick at the foot and thins out upward, and sits in some panes more than others.
            elif (u * 7 + v * 11 + u * v) % 23 < (9 if v > 84 else 5 if v > 66 else 2) + (4 if (cell[0] * 5 + cell[1] * 3) % 4 == 0 else 0): c = DIRT
            pic.putpixel((u, v), c)
    return pic
lay("glass_a", glass({(2, 0, 0), (5, True, 9)}, {(-3, 2, 0)}), (320, 384), GLASS)
lay("glass_b", glass({(0, 0, 0), (1, 0, 0), (0, -1, 0), (1, -1, 0), (2, -2, 0), (2, -1, 0), (4, -4, 0), (4, False, 9), (5, False, 9), (-2, 1, 0), (3, -3, 0), (2, -3, 0), (6, True, 9), (2, False, 9), (-1, -1, 0)}, {(-1, 2, 0), (1, -2, 0), (3, False, 9)}), (360, 384), GLASS)
# c: most of it is out. Grey sky stands where the panes were, with the lead bent and shards left at the edge and the top.
SKY_GREY = tuple(bytes.fromhex("8b949a")) + (255,)
ruined = glass(set())
for v in range(96):
    for u in range(40):
        if v > 26 + 9 * math.sin(u / 5) + (u * 7) % 5 and 5 + 3 * math.sin(v / 7) < u < 33 + 4 * math.sin(v / 5): ruined.putpixel((u, v), SKY_GREY)
        if v > 40 and (abs(u - 13 - 3 * math.sin(v / 11)) < 0.6 or abs(v - 66 - u * 0.2) < 0.6): ruined.putpixel((u, v), LEAD)
lay("glass_c", ruined, (128, 416), GLASS + [SKY_GREY])

# Weeds and ivy: small leaves over dark. And the bare earth under the slabs.
LEAF = hexes("1d2a1c 2c3f27 3f5631 566c3a")
leaf = Image.new("RGBA", (32, 32), LEAF[0])
for i in range(70):
    a, b, c = dice.randrange(32), dice.randrange(32), LEAF[1 + i % 3]
    for du, dv in ((0, 0), (1, 0), (0, 1), (1, 1), (2, 1), (1, 2)): leaf.putpixel(((a + du) % 32, (b + dv) % 32), c)
lay("leaf", leaf, (168, 416), LEAF)
EARTH = hexes("2a231d 352c24 40362b 5a5148")
earth = Image.new("RGBA", (32, 32), EARTH[1])
for i in range(160): earth.putpixel((dice.randrange(32), dice.randrange(32)), EARTH[(0, 0, 2, 2, 2, 3)[i % 6]])
lay("earth", earth, (200, 416), EARTH)

# What the sun carries through it: the panes without the lead, on black, with room round the edge for the lamp's soft rim.
light = Image.new("RGB", (128, 128), "black")
light.paste(out.crop((360, 384, 400, 480)).convert("RGB"), (44, 16))
light.save(HERE / "chapel_light.png")
light.paste(out.crop((128, 416, 168, 512)).convert("RGB"), (44, 16))
light.save(HERE / "chapel_light_b.png")

# A runner, once red: worn grey down the middle, a narrow edge, two patches. 48 wide.
CLOTH = hexes("553a37 4a3231 3b2829 5d4a40 5b534a 6a5f4b 2e2020")
run = Image.new("RGBA", (48, 96), CLOTH[1])
for v in range(96):
    for u in range(48):
        c = CLOTH[(u + v) % 2]
        if (u // 2 * 7 + v // 3 * 5) % 13 == 0: c = CLOTH[2]
        d = abs(u - 24 + 3 * math.sin(v / 9))
        if d < 13 and (u * 5 + v * 3) % 7 < (5 if d < 7 else 3): c = CLOTH[4] if d < 7 else CLOTH[3]
        if u in (3, 44) and (v * 7 + u) % 31 < 20: c = CLOTH[5] if v % 9 < 7 else CLOTH[4]
        if u in (0, 47): c = CLOTH[6]
        run.putpixel((u, v), c)
for x, y, w, h in ((9, 58, 13, 16),):
    for v in range(h):
        for u in range(w): run.putpixel((x + u, y + v), CLOTH[6] if u in (0, w - 1) or v in (0, h - 1) else CLOTH[3])
lay("runner", run, (400, 384), CLOTH)

# The cloth on her table: old white linen with a plain red band above the hem. 64 x 40, the hem at the foot.
LINEN = hexes("a89a7c 95876b 7c705a 61573f 6c463b 583830 877552 6a5b3d")
cloth = Image.new("RGBA", (64, 40), LINEN[0])
for v in range(40):
    for u in range(64):
        fold = (u + v // 14) % 16
        c = LINEN[2] if fold in (0, 1) else LINEN[1] if fold in (2, 3, 9) else LINEN[0]
        if 27 <= v <= 31: c = LINEN[5] if fold in (0, 1) else LINEN[4]
        if v == 39: c = LINEN[3]
        # Two old stains with a darker rim, and a square of other linen sewn over a tear.
        for a, b, p, q in ((40, 14, 7, 5), (8, 23, 7, 5)):
            r = ((u - a) / p) ** 2 + ((v - b) / q) ** 2
            if r < 1: c = LINEN[7] if r > 0.72 else LINEN[6]
        if 22 <= u <= 31 and 9 <= v <= 19: c = LINEN[3] if u in (22, 31) or v in (9, 19) else LINEN[1]
        cloth.putpixel((u, v), c)
lay("altar", cloth, (448, 384), LINEN)
out.save(HERE / "chapel_atlas.png")
(HERE / "chapel_regions.json").write_text(json.dumps(regions, indent=1), encoding="utf-8", newline="\n")
print("filled to", foot + 64)
