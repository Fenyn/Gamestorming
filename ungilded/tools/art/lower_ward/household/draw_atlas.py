"""Paint the atlas of the household things (piece 8 of the lower ward), 64 pixels to a metre.

    python tools/art/lower_ward/household/draw_atlas.py

Every colour comes from the ramps below, the table in design/world/lower_ward/REFERENCES.md. REGIONS goes to regions.json.
The things are small, so each surface is a few broad steps and one mark that tells what it is made of.
"""
import json
import math
import random
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parent
W = H = 512
R = {
    "damp": "12171a 1a2124 242c2f 30393b 3e4847",
    "wood": "1c1613 2b211b 3d3026 504032 645240",
    "brick": "241917 35231f 482f29 5b3c33 6e4a3d",
    "plaster": "3f372f 51473c 63584a 756959",
    "iron": "1a1c21 282b31 3a3e45",
    "worn": "30211a 453024 5c4231 704c25 916e46",
    "grey": "353034 4a4447 625a59 7c7370",
    "slate": "181b24 20242f 2a2f3b 353b48 424956",
    "moss": "090b04 141b0b 1f2815 2c3a20",
}
R = {k: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in v.split()] for k, v in R.items()}
REGIONS = {}
img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
px = img.load()
shelf = [0, 0, 0]


def paint(name, w, h, f):
    """f(x, y) gives (ramp, step)."""
    if shelf[0] + w > W:
        shelf[0], shelf[1], shelf[2] = 0, shelf[1] + shelf[2], 0
    ox, oy = shelf[0], shelf[1]
    REGIONS[name] = [ox, oy, w, h]
    shelf[0] += w
    shelf[2] = max(shelf[2], h)
    assert oy + h <= H, name
    for y in range(h):
        for x in range(w):
            ramp, step = f(x, y)
            px[ox + x, oy + y] = R[ramp][max(0, min(len(R[ramp]) - 1, int(step)))] + (255,)


def noise(seed, cell, w=64, h=64):
    """Wrapping value noise, 0 to 1."""
    rnd = random.Random(str(seed))
    nx, ny = w // cell, h // cell
    g = [[rnd.random() for _ in range(nx)] for _ in range(ny)]

    def at(x, y):
        fx, fy = (x % w) / cell, (y % h) / cell
        i, j = int(fx), int(fy)
        u, v = fx - i, fy - j
        a, b = g[j % ny][i % nx], g[j % ny][(i + 1) % nx]
        c, d = g[(j + 1) % ny][i % nx], g[(j + 1) % ny][(i + 1) % nx]
        return (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v
    return at


n4, n8 = noise("four", 4), noise("eight", 8)

# Clay and glaze. "glazed" has a pale glaze that stops short of the foot.
paint("clay", 64, 32, lambda x, y: ("brick", 2.3 + n8(x, y) * 1.6 + (y % 8 == 0) * 0.7))
paint("clay_dark", 32, 32, lambda x, y: ("brick", n4(x, y) * 1.6))
paint("glazed", 64, 32, lambda x, y: ("plaster", 2 + n8(x, y) * 1.8))
paint("pale_in", 32, 32, lambda x, y: ("plaster", 1 + n4(x, y) * 1.3))
paint("crack", 8, 16, lambda x, y: ("brick", 0))
paint("water", 16, 16, lambda x, y: ("damp", 2.6 + (n4(x, y) > 0.6) * 1.6))
# Woven things: rows of short strokes, every second row moved by half a stroke.
paint("wicker", 64, 32, lambda x, y: ("worn", 1 if y % 3 == 2 else 3 if (x + (y // 3 % 2) * 4) % 8 and y % 3 == 0 else 2))
paint("cane", 32, 16, lambda x, y: ("worn", 2 if x % 5 == 4 else 3 if x % 5 == 3 or n4(x, y) > 0.72 else 4 if x % 5 == 0 else 3))
paint("wicker_in", 32, 32, lambda x, y: ("worn", 0.4 + (y % 3 == 0) * 0.8 + n4(x, y) * 0.6))
paint("cord", 32, 16, lambda x, y: ("worn", 2 + ((x + y) % 4 < 2) * 2))
paint("rope", 32, 16, lambda x, y: ("plaster", 0.8 + ((x + y) % 5 < 3) * 1.7))
# Cloth: broad folds, then the weave only as a hint.
paint("sacking", 64, 64, lambda x, y: ("worn", (2 if n8(x, y) > 0.4 else 1) - (y % 6 == 0 and n4(x, y) > 0.45)))
paint("sack_patch", 16, 16, lambda x, y: ("plaster", 3) if (x in (1, 14) or y in (1, 14)) and (x + y) % 3 == 0 else ("plaster", 0.6 + n4(x, y) * 0.9))
paint("linen", 64, 64, lambda x, y: ("grey", 2.6 + (n8(x, y) - 0.4) * 1.4))
paint("shirt", 64, 64, lambda x, y: ("plaster", 1) if 3 <= x < 9 and 13 <= y < 20 and (x in (3, 8) or y in (13, 19)) and (x + y) % 2 else ("slate", 4) if 3 <= x < 9 and 13 <= y < 20 else ("grey", 2) if y > 23 or n8(x, y) < 0.3 else ("grey", 3))
paint("linen_dark", 32, 32, lambda x, y: ("grey", 0.6 + n4(x, y) * 0.9))
paint("hem", 32, 8, lambda x, y: ("grey", 1.2 + (x % 3 == 0) * 1.4))
paint("cloth_brick", 32, 32, lambda x, y: ("brick", 2.2 + n4(x, y) * 1.5))


def stripes(x, y):
    """The spare blanket: undyed wool. Its two rust stripes near each end have nearly washed out."""
    e = min(x % 64, 63 - x % 64) % 32
    if e in (5, 6, 7, 10):
        return ("brick", 4) if n4(x, y) > 0.42 else ("grey", 1)
    return "grey", 1 if n8(x, y) < 0.33 else 2


paint("blanket", 64, 64, stripes)
paint("wool_patch", 16, 16, lambda x, y: ("plaster", 3) if (x in (1, 9) or y in (1, 8)) and (x + y) % 2 else ("slate", 3 + (n4(x, y) > 0.5)))
paint("wool_patch_b", 16, 16, lambda x, y: ("grey", 3) if (x in (1, 7) or y in (1, 6)) and (x + y) % 2 else ("worn", 1 + (n4(x, y) > 0.5)))
# The kettle: brown copper above, burnt black from below.
paint("kettle", 64, 16, lambda x, y: ("brick", 2) if n4(x, y) > 0.72 else ("worn", 0.4 + n8(x, y) * 1.2))
paint("kettle_low", 64, 16, lambda x, y: ("worn", 0) if y < 1 and n4(x, 5) > 0.45 else ("iron", 0.2 + n4(x, y) * 1.3))
# Leather, wood, iron.
paint("leather", 64, 32, lambda x, y: ("worn", 1.1 + n8(x, y) * 1.5))
paint("leather_lit", 32, 16, lambda x, y: ("worn", 2.2 + n4(x, y) * 0.9))
paint("sole", 32, 8, lambda x, y: ("wood", 0.4 + (x % 4 == 0)))
paint("dark", 16, 16, lambda x, y: ("iron", 0))
paint("iron", 32, 32, lambda x, y: ("iron", 0.6 + n4(x, y) * 2.2))
paint("iron_worn", 32, 16, lambda x, y: ("grey", 0.5 + n4(x, y) * 1.5))
paint("turned_wood", 64, 32, lambda x, y: ("wood", 2.8 + (y % 6 == 0) * 1.0 + n8(x, y) * 1.2))
paint("wood_in", 32, 32, lambda x, y: ("wood", 1.2 + n4(x, y) * 1.0))
paint("toy", 32, 32, lambda x, y: ("worn", 3 + n4(x, y) * 1.5))
paint("toy_new", 16, 16, lambda x, y: ("plaster", 3))
paint("toy_mane", 16, 16, lambda x, y: ("wood", 1 + (x % 3 == 0)))
# Hung food.
paint("onion", 32, 16, lambda x, y: ("worn", 4 - (x % 8 == 0) * 1.0 - (y > 9) * 1.4 - (y < 2) * 1.0))
paint("onion_red", 32, 16, lambda x, y: ("brick", 4 - (x % 8 == 0) * 1.2 - (y > 11) * 1.4))
paint("dry_leaf", 16, 32, lambda x, y: ("plaster", 1.4 + (x % 4 < 2) * 1.2 + n4(x, y)))
paint("herb", 32, 32, lambda x, y: ("plaster", 2) if n4(x, y) > 0.72 else ("moss", 3) if n4(y, x) > 0.35 else ("moss", 2))
paint("herb_red", 32, 16, lambda x, y: ("brick", 4 if n4(x, y) > 0.45 else 2))
paint("stem", 16, 16, lambda x, y: ("plaster", 0.8 + (x % 3 == 0) * 1.6))
# More cloth, each in its own colour, so a crowded wall does not run together.
paint("blue_cloth", 64, 64, lambda x, y: ("grey", 2) if 9 <= x < 15 and 17 <= y < 23 else ("grey", 1) if y > 25 and n4(x, y) > 0.5 else ("slate", 4 if n8(x, y) > 0.5 else 3))
paint("blue_dark", 32, 32, lambda x, y: ("slate", 1.2 + n4(x, y) * 0.9))
paint("cloak", 64, 64, lambda x, y: ("wood", 2 + n4(x, y) * 2) if y > 34 + n4(x, 0) * 4 else ("plaster", 3) if 14 <= x < 21 and 20 <= y < 28 and (x in (14, 20) or y in (20, 27)) and (x + y) % 2 else
      ("wood", 3) if 14 <= x < 21 and 20 <= y < 28 else ("moss", 3) if n8(x, y) > 0.42 else ("moss", 2))
paint("trousers", 32, 32, lambda x, y: ("plaster", 3) if 6 <= x < 13 and 12 <= y < 19 and (x in (6, 12) or y in (12, 18)) and (x + y) % 2 else
      ("brick", 3.2) if 6 <= x < 13 and 12 <= y < 19 else ("wood", 2.4 + n4(x, y) * 1.4))
paint("check", 32, 32, lambda x, y: ("brick", 3.4) if x % 10 < 3 and y % 10 < 3 else ("brick", 2.4) if x % 10 < 3 or y % 10 < 3 else ("grey", 3))
paint("sacking_pale", 64, 64, lambda x, y: ("plaster", (3 if n8(x, y) > 0.5 else 2) - (y % 6 == 0 and n4(x, y) > 0.45)))
RUG = [("brick", 2), ("grey", 0), ("wood", 3), ("plaster", 1), ("brick", 2), ("wood", 2), ("slate", 3), ("grey", 1), ("wood", 3), ("plaster", 0)]


def rug(x, y):
    """Rag strips woven across, each a few pixels wide, with loose ends at both short sides."""
    ramp, step = RUG[(x // 4 * 7 + x // 20) % len(RUG)]
    if y % 3 == (x // 4) % 3:
        step -= 1
    if n8(x, y) > 0.72:
        step -= 1 + (n4(x, y) > 0.7)
    return ramp, step


paint("rug", 60, 36, rug)
QUILT = [(0, 0, 18, 24, "brick", 2.6), (18, 0, 26, 18, "brick", 3.4), (18, 18, 14, 22, "plaster", 1.6), (0, 24, 18, 20, "slate", 3.0), (32, 18, 13, 30, "brick", 2.8),
         (0, 44, 26, 28, "brick", 3.2), (18, 40, 14, 10, "grey", 2.0), (26, 48, 19, 24, "worn", 1.6)]


def curtain(x, y):
    """An old red curtain mended until half of it is other cloth. Pale stitches run along the seams."""
    for a, b, w, h, ramp, base in QUILT:
        if a <= x < a + w and b <= y < b + h:
            if (x == a and a or y == b and b) and (x + y) % 3 < 2:
                return "plaster", 2.6
            return ramp, base + n4(x, y) * 0.9 - (y > 68)
    return "brick", 2


paint("curtain", 45, 72, curtain)
# The game board: two browns, the paler one rubbed.
paint("board", 20, 20, lambda x, y: ("wood", 0) if min(x, y, 19 - x, 19 - y) < 1 else ("wood", 4 - (n4(x, y) > 0.6)) if ((x - 1) // 3 + (y - 1) // 3) % 2 else ("wood", 1 + (n4(x, y) > 0.7)))
# Jars, straw and wax.
paint("green_glaze", 32, 32, lambda x, y: ("moss", 3) if y % 9 or x % 2 else ("plaster", 2))
paint("slate_glaze", 32, 32, lambda x, y: ("slate", 3.2 + n4(x, y) * 1.5))
paint("tin", 32, 32, lambda x, y: ("grey", 1.2 + (x % 11 < 3) * 1.8))
paint("straw", 32, 32, lambda x, y: ("worn", 2 if x % 4 == 0 else 3 if n4(x, y) > 0.3 or y > 22 else 4))
paint("wax", 16, 16, lambda x, y: ("grey", 3) if n4(x, y) > 0.4 else ("plaster", 3))
paint("wicker_grey", 64, 32, lambda x, y: ("wood", 0 if y % 3 == 2 else 4 - (y % 3) - ((x + (y // 3 % 2) * 4) % 8 == 0) * 2))
paint("root", 32, 16, lambda x, y: ("plaster", 3) if y > 6 else ("brick", 3.6))

# The forge: soot, burnt hide, dented metal, blank paper, split logs.
paint("coal", 32, 32, lambda x, y: ("iron", 2) if n4(x, y) > 0.8 else ("damp", n8(x, y) * 1.7))
paint("sooty", 64, 32, lambda x, y: ("damp", 0.4 + n4(x, y)) if y < 7 + n8(x, 3) * 9 else ("plaster", 0.2 + n8(x, y) * 1.2))
paint("hide", 48, 64, lambda x, y: ("worn", 3) if (x in (2, 45) or y in (2, 61)) and (x + y) % 3 else ("wood", 1) if n4(x, y) > 0.8 and y > 22 else ("worn", 0.9 + n8(x, y) * 1.4 - (y > 48)))
paint("hide_dark", 32, 32, lambda x, y: ("worn", 0.3 + n4(x, y) * 1.3))
paint("copper", 64, 32, lambda x, y: ("worn", 4) if n4(x, y) > 0.8 else ("brick", 2.6 + n8(x, y) * 1.8) if y < 22 else ("brick", 0.8 + n4(x, y)))
paint("pan_in", 32, 32, lambda x, y: ("iron", 0.5 + n8(x, y) * 2.4))
paint("steel", 32, 32, lambda x, y: ("grey", 0.9 + n8(x, y) * 1.6))
paint("rust", 64, 16, lambda x, y: ("brick", 1 + n4(x, y) * 1.8) if n8(x, y) > 0.42 else ("iron", 1 + n4(x, y) * 1.9))
paint("paper", 32, 32, lambda x, y: ("plaster", 2) if n8(x, y) > 0.72 else ("plaster", 3) if n4(x, y) > 0.25 else ("grey", 3))
paint("crust", 16, 16, lambda x, y: ("worn", 1.6 + n4(x, y) * 1.6))
paint("crumb", 16, 16, lambda x, y: ("plaster", 2.5 + n4(x, y) * 1.4))
paint("bark", 64, 16, lambda x, y: ("wood", 0.6 + n4(x, y * 2) * 1.8))
paint("split", 64, 16, lambda x, y: ("worn", 3.2 + n4(x, y) * 1.4) if y % 4 else ("wood", 4))
paint("log_end", 16, 16, lambda x, y: ("plaster", 3) if n4(x, y) > 0.35 else ("plaster", 2))
paint("mend", 16, 16, lambda x, y: ("grey", 0) if min(x, y, 9 - x, 9 - y) < 1 and (x + y) % 3 == 0 else ("grey", 2.4))

# The second bed: striped ticking, greyed, with straw at the seams.
paint("ticking", 64, 64, lambda x, y: ("slate", 3) if x % 9 < 2 else ("plaster", 1) if n8(x, y) > 0.7 else ("plaster", 2.3) if n4(x, y) > 0.3 else ("grey", 2))
paint("wool_brown", 64, 64, lambda x, y: ("worn", 1) if x % 16 < 2 or y % 16 < 2 else ("wood", 2.2 + n8(x, y) * 1.6))

# Charcoal sacks: greyed cloth, dust rubbed into it.
paint("coal_cloth", 64, 64, lambda x, y: ("grey", 0) if n8(x + 20, y) > 0.68 else ("wood", 2) if y % 5 == 0 and n4(x, y) > 0.5 else ("plaster", 0.3 + n8(x, y) * 1.3))

img.save(HERE / "atlas.png")
(HERE / "regions.json").write_text(json.dumps(REGIONS, indent=1), encoding="utf-8")
allowed = {c + (255,) for ramp in R.values() for c in ramp} | {(0, 0, 0, 0)}
print(len(REGIONS), "regions, shelf", shelf, "stray colours", {c for _, c in img.getcolors(9999)} - allowed)
