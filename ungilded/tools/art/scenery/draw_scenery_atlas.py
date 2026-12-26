"""Paint the scenery atlas and its palettes.

    python tools/art/scenery/draw_scenery_atlas.py

atlas.png holds ramp steps, not colours: red = step (0 dark .. 7 light) * 32, green = ramp row * 16, alpha 0 or 255.
palette_<season>.png is 8 x 16: one row for each ramp. A season is a new palette file, never a new model.
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

HERE = Path(__file__).parent
SIZE = 256
LEAF, NEEDLE, BARK, STONE, GRASS, PETAL_A, PETAL_B, MOSS, WOOD = range(9)

# Region: x, y, w, h. build_scenery.gd carries the same table.
REGIONS = {
    "leaf_a": (0, 0, 64, 64), "leaf_b": (64, 0, 64, 64), "leaf_fill": (128, 0, 64, 64),
    "bough": (192, 0, 32, 64), "needle_fill": (224, 0, 32, 64),
    "bark": (0, 64, 64, 64), "stone": (64, 64, 64, 64), "moss": (128, 64, 64, 64), 
    "blade": (0, 128, 8, 32), "petal_a": (8, 128, 8, 8), "petal_b": (16, 128, 8, 8), "stem": (24, 128, 8, 32),
    "spike": (32, 128, 8, 16), "heart": (40, 128, 8, 8), "cap": (48, 128, 16, 16),
}

SUMMER = {
    LEAF: "14282f 17363c 16484a 125a4a 14704e 1d8850 3a9c56 62b468",
    NEEDLE: "0a1f2a 10303c 134048 14524e 166654 1c7a5a 34946a 5ab084",
    BARK: "211c22 30272b 3f3330 4d3f35 5a4e40 6c5d4a 7f6e57 958366",
    STONE: "2a3336 3a4548 485456 566366 667476 788688 8d9a9a a6b0ac",
    GRASS: "1c3c2e 23482f 2a5836 336a3c 3e7e44 4c924c 66a858 88be6a",
    PETAL_A: "14345c 1a4a80 1f66a8 2684cc 38a4e4 60c4f4 98e0fc d0f4ff",
    PETAL_B: "5c1c30 802838 a83844 cc5048 e47050 f49460 fcbc78 ffe0a0",
    MOSS: "24382c 2f4a34 3a5c3c 487044 58844c 6c9a58 84b068 a0c67c",
    WOOD: "2a1e1c 3a2a24 4c372c 5e4636 725642 886a50 a08262 b89c78",
}
SEASONS = {
    "summer": {},
    "autumn": {
        LEAF: "3a1a20 5a2424 7c3224 a04624 c26028 dc802e eea23c fcc45c",
        GRASS: "3a3424 4c422a 625430 7a6838 928044 aa9852 c2b064 d8c87c",
    },
    "swamp": {
        LEAF: "1c2620 26332a 324234 3e523c 4c6444 5c764c 6e8a56 86a066",
        NEEDLE: "18241f 223029 2d3f34 384e3e 456048 547252 66865e 7c9c70",
        GRASS: "28301f 353f27 434f2e 526036 62733f 74874a 8a9c5a a4b472",
    },
    "snow": {
        LEAF: "2c4258 3e5a72 587890 7a9ab0 9eb8ca c0d2de dce8f0 f4fafe",
        NEEDLE: "16303f 1e4454 2c5c6a 5a8698 94b4c4 bed2de dce8f0 f4fafe",
        GRASS: "3a5260 4e6876 68828e 869ea8 a4b8c0 c0d0d6 dae4e8 f0f6f8",
        MOSS: "56707e 6c8894 88a0aa a4b8c0 bccdd4 d2dee4 e6eef2 f8fcfe",
    },
    "dead": {
        LEAF: "2a2422 3a302a 4c3f34 5e4e3e 726048 887454 a08a64 b8a27a",
        NEEDLE: "2a2422 382e28 483a30 5a4838 6e5a44 846e52 9a8464 b09a78",
        GRASS: "38301f 4a4028 5c5032 70623c 847648 9a8a58 b0a06c c8b886",
    },
}

img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
px = img.load()


def put(region, x, y, step, row, wrap=False):
    rx, ry, w, h = REGIONS[region]
    if wrap:
        x, y = x % w, y % h
    if 0 <= x < w and 0 <= y < h:
        px[rx + x, ry + y] = (max(0, min(7, int(step))) * 32, row * 16, 0, 255)


def leaf(region, cx, cy, ang, length, width, step, row, wrap=False):
    """One pointed leaf from its stalk (cx, cy) along ang: dark rim below, a light half and a shaded half."""
    c, s = math.cos(ang), math.sin(ang)
    r = int(length + 2)
    for y in range(int(cy) - r, int(cy) + r + 1):
        for x in range(int(cx) - r, int(cx) + r + 1):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            u, v = (dx * c + dy * s) / length, -dx * s + dy * c
            if not 0 <= u <= 1:
                continue
            half = width * 0.5 * (math.sin(math.pi * min(1, u * 0.85 + 0.12)) ** 0.8) * (1 if u < 0.6 else (1 - u) / 0.4 * 0.75 + 0.25)
            if abs(v) > half + 0.9:
                continue
            if abs(v) > half:
                if v * c > 0 or u > 0.9:
                    put(region, x, y, step - 1, row, wrap)
                continue
            up = -v * c + u * 0.0 > 0
            put(region, x, y, step + (1 if up else 0) + (1 if up and u > 0.55 else 0), row, wrap)


def leaf_card(region, seed):
    rnd = random.Random(seed)
    w = REGIONS[region][2]
    mid = w / 2
    items = []
    for ring, (radius, count, step) in enumerate([(19, 14, 2), (13, 11, 3), (7, 8, 4), (2, 5, 5)]):
        for i in range(count):
            a = math.tau * (i + rnd.random() * 0.7) / count
            r = radius + rnd.uniform(-3, 2)
            x, y = mid + math.cos(a) * r, mid + math.sin(a) * r * 0.92
            items.append((ring, x, y, a + rnd.uniform(-0.5, 0.5), step - (1 if math.sin(a) > 0.45 else 0) ))
    for ring, x, y, a, step in items:
        leaf(region, x, y, a, rnd.uniform(12, 15), rnd.uniform(8.5, 10), step, LEAF)


def leaf_fill():
    rnd = random.Random(7)
    for y in range(64):
        for x in range(64):
            put("leaf_fill", x, y, 1, LEAF)
    for _ in range(90):
        leaf("leaf_fill", rnd.uniform(0, 64), rnd.uniform(0, 64), rnd.uniform(0.6, 2.5), rnd.uniform(12, 15), 9, rnd.choice([1, 2, 2]), LEAF, wrap=True)


def bough(region, fill=False):
    """Rows of needle scales, laid from the tip up so each row overlaps the one below it."""
    rnd = random.Random(3)
    w, h = REGIONS[region][2:]
    if fill:
        for y in range(h):
            for x in range(w):
                put(region, x, y, 0, NEEDLE)
    for y in range(h - 12, -10, -6):
        t = (y + 8) / h
        half = 15.5 if fill else 15 * (1 - max(0, t - 0.3) / 0.7) ** 0.75 if t > 0.3 else 11 + 4 * t / 0.3
        n = max(1, int(half * 2 / 7.5))
        for i in range(n + 1):
            off = (i / max(1, n) * 2 - 1) if n else 0
            x = w / 2 + off * (half - 2) + rnd.uniform(-0.8, 0.8)
            edge = abs(off)
            step = (2 if fill else 3 + t * 2.2) - edge * 1.5
            leaf(region, x, y, math.pi / 2 - off * 0.45, 13, 7.5, round(step), NEEDLE, wrap=fill)


def bark():
    rnd = random.Random(11)
    for x in range(64):
        base = 2 + (x // 3 * 7919 % 5) * 0.5
        for y in range(64):
            wob = int(2 * math.sin(math.tau * y / 64 + x * 0.2))
            k = (x + wob) % 64
            groove = k % 7 in (0,) or (k % 11 == 5 and (y // 9 + k) % 3)
            v = 1 if groove else 2 + (k * 13 % 7) / 3 + (1 if k % 7 == 1 else 0)
            if (y + k * 5) % 23 == 0 and not groove:
                v -= 1
            put("bark", x, y, round(v), BARK)
    for _ in range(5):
        x, y = rnd.randrange(64), rnd.randrange(64)
        for a in range(0, 360, 20):
            put("bark", x + round(2.4 * math.cos(math.radians(a))), y + round(3.6 * math.sin(math.radians(a))), 1, BARK, True)


def stone(region, row):
    """Worn stone: broad patches one step apart, pits and a few cracks. Tiles both ways."""
    rnd = random.Random(23 + row)
    seeds = [(rnd.randrange(64), rnd.randrange(64), rnd.choice([3, 4, 4, 5])) for _ in range(26)]
    for y in range(64):
        for x in range(64):
            def d(s):
                dx, dy = abs(x - s[0]), abs(y - s[1])
                return min(dx, 64 - dx) ** 2 + (1.5 * min(dy, 64 - dy)) ** 2
            two = sorted(seeds, key=d)[:2]
            v = two[0][2]
            if (x * 7 + y * 13 + (x * y) % 5) % 29 == 0:
                v -= 1
            put(region, x, y, v, row)
    for _ in range(6):
        x, y = rnd.randrange(64), rnd.randrange(64)
        for _ in range(rnd.randrange(8, 18)):
            put(region, x, y, 2, row, True)
            put(region, x, y + 1, 5, row, True)
            x += rnd.choice([1, 1, 0]); y += rnd.choice([0, 1, -1, 0])


def moss():
    stone("moss", MOSS)
    rnd = random.Random(5)
    for _ in range(150):
        x, y = rnd.randrange(64), rnd.randrange(64)
        for dx, dy, v in ((0, 0, 6), (1, 0, 5), (0, 1, 3), (1, 1, 2)):
            put("moss", x + dx, y + dy, v, MOSS, True)


def small():
    for y in range(32):
        t = y / 31  # 0 at the tip
        for x in range(8):
            put("blade", x, y, 6.4 - 4.6 * t - (1.2 if x >= 4 else 0) + (0.8 if x == 3 else 0), GRASS)
            put("stem", x, y, 4 - 2 * t, GRASS)
    for y in range(8):
        for x in range(8):
            d = math.hypot(x - 3.5, y - 3.5)
            put("petal_a", x, y, 6 - y * 0.35, PETAL_A)
            put("petal_b", x, y, 5.5 - y * 0.35, PETAL_B)
            put("heart", x, y, 7 - d * 0.4, PETAL_B)
    for y in range(16):
        for x in range(16):
            put("cap", x, y, 6 - y * 0.25 - (1.5 if (x * 3 + y) % 7 == 0 and y > 5 else 0), WOOD)
        for x in range(8):
            put("spike", x, y, 6 - (y % 4) - (1 if x >= 4 else 0), PETAL_A)


leaf_card("leaf_a", 1)
leaf_card("leaf_b", 2)
leaf_fill()
bough("bough")
bough("needle_fill", fill=True)
bark()
stone("stone", STONE)
moss()
small()
img.save(HERE / "atlas.png")


def ramp(text):
    out = [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in text.split()]
    assert len(out) == 8, text
    return out


for season, change in SEASONS.items():
    pal = Image.new("RGB", (8, 16), (255, 0, 255))
    for row, text in {**SUMMER, **change}.items():
        for i, colour in enumerate(ramp(text)):
            pal.putpixel((i, row), colour)
    pal.save(HERE / f"palette_{season}.png")

pal = Image.open(HERE / "palette_summer.png")
view = Image.new("RGBA", img.size)
for y in range(SIZE):
    for x in range(SIZE):
        r, g, _, a = px[x, y]
        if a:
            view.putpixel((x, y), pal.getpixel((r // 32, g // 16)) + (255,))
view.crop((0, 0, 256, 160)).resize((1536, 960), 0).save(HERE / "atlas_view.png")
print("ok")
