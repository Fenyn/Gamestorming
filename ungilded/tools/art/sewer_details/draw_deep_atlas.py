"""Draw the paint for the details of rooms S3 to S9 into deep_atlas.png, with its map in deep_regions.json.

    python tools/art/sewer_details/draw_deep_atlas.py

The first atlas is full, so this is a second one. It copies some paints from the first. 64 pixels to a metre.
"""
import json
import math
import random
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parent
R = {
    "weed": "22352a 33503a 48694a 64865a",
    "stone": "20272a 313b3f 465256 5d6a6d 748082",
    "old": "231d1b 372e2b 4e423c 665950 7d7064",
    "silt": "1e1e18 2c2c23 3c3b2f 4d4a3b",
    "earth": "19130f 2a1f18 3e2e23 543f30",
    "brick": "1f1917 2c2320 3b2f2a 4b3c35 5b4b43",
    "mortar": "3a3733 524e48 6a655d",
    "foam": "2c3d33 3c5144 4b6353",
    "root": "2e2722 473b32 65574a 84776a",
    "pale": "77736c 8e8a80",
    "web": "6f7472 8e9390",
    "grease": "0c0a08 1a1410",
    "lime": "374350 435162 516075 61728c",
    "mud": "141a17 1e2723 2a3530 38443c",
    "mat": "26241f 3a372f 4f4b41 656054 7b7567",
    "bone": "4d4b41 68655a 827f70",
    "raw": "6b4a3c 7f5a49",
    "leaf": "2b2118 41311f 5a4629",
    "void": "070606 0f0d0c",
}
R = {k: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in v.split()] for k, v in R.items()}
W = H = 512
img = Image.new("RGBA", (W, H))
px = img.load()
REGIONS = {}
shelf = [0, 0, 0]


def room(name, w, h):
    if shelf[0] + w > W:
        shelf[0], shelf[1], shelf[2] = 0, shelf[1] + shelf[2], 0
    at = shelf[0], shelf[1]
    REGIONS[name] = [*at, w, h]
    shelf[0] += w
    shelf[2] = max(shelf[2], h)
    assert at[1] + h <= H, name
    return at


def paint(name, w, h, f):
    """f(x, y) gives (ramp, step) or (ramp, step, alpha), or None for a hole."""
    ox, oy = room(name, w, h)
    for y in range(h):
        for x in range(w):
            got = f(x, y)
            if got is not None:
                ramp = R[got[0]]
                px[ox + x, oy + y] = ramp[max(0, min(len(ramp) - 1, int(got[1])))] + (int(255 * (got[2] if len(got) > 2 else 1)),)


def noise(seed, cell, w=128, h=128):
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


n2, n4, n8, n16 = noise("two", 2), noise("four", 4), noise("eight", 8), noise("sixteen", 16)

first, src = json.loads((HERE / "regions.json").read_text(encoding="utf-8")), Image.open(HERE / "atlas.png").convert("RGBA")
for name in "rope sacking linen_dark cloth_brick straw rust iron iron_worn wood_in blue_dark".split():
    x, y, w, h = first[name]
    img.paste(src.crop((x, y, x + w, y + h)), room(name, w, h))

paint("old_wood", 96, 32, lambda x, y: ("old", 0.9 + n8(x // 3, y * 3) * 2.6 - (y % 8 == 0) * 1.2 + (n4(x // 2, y * 2) > 0.8)))
paint("wet_wood", 96, 32, lambda x, y: ("old", 0.1 + n8(x // 3, y * 3) * 2.4 - (y % 8 == 0)))
paint("sawn", 16, 16, lambda x, y: ("old", 2 + 1.4 * math.sin(math.hypot(x - 6, y - 7) * 1.5)))
paint("earth", 96, 64, lambda x, y: ("earth", 0.4 + n8(x, y) * 1.6 + n2(x, y) * 1.3))
paint("silt", 128, 80, lambda x, y: ("silt", 0.3 + n16(x, y) * 1.4 + n4(x, y * 2) * 1.4 + (n2(x, y) > 0.86)))
paint("brick", 64, 32, lambda x, y: ("brick", 1.2 + n8(x, y) * 2.2 + n2(x, y) * 0.9 - (n4(x + 9, y) > 0.82)))
paint("mortar", 32, 32, lambda x, y: ("mortar", 0.4 + n4(x, y) * 1.6 + n2(x, y) * 0.7))
paint("lime_set", 32, 32, lambda x, y: ("lime", 1.4 + n8(x, y) * 1.6 + n2(x, y) * 0.8))
paint("roots", 64, 16, lambda x, y: ("root", 0.6 + n4(x // 3, y * 3) * 2.6))
paint("leaf", 16, 16, lambda x, y: ("leaf", n4(x, y * 2) * 3))
paint("void", 16, 16, lambda x, y: ("void", n4(x, y) * 2))
paint("stone", 64, 48, lambda x, y: ("stone", 1.0 + n8(x, y) * 1.7 + n2(x, y) * 0.8 + (y < 2) * 1.2 - (y > 45) * 1.2))


def weed(x, y):
    """One ribbon in each 8 pixel column, notched along its edges and narrowing to its tip."""
    half = (3.2 - y / 40 * 2.2) * (0.75 + 0.5 * n4(x // 8 * 13, y))
    off = abs(x % 8 - 3.5 - math.sin(y / 6 + x // 8 * 2) * 0.8)
    return None if off > half else ("weed", 0.5 + n4(x, y // 3) * 2.2 + (off < 0.8) * 0.9 - y / 60)


paint("weed", 32, 40, weed)

# Marks. These draw with their alpha.
STROKES = [(3, 0), (7, 1), (11, 0), (15, -1), None, (25, 0), (29, 1), (33, 0), (37, 1), None, (47, 0), (51, -1), (55, 0)]


def tally(x, y):
    for i, s in enumerate(STROKES):
        if s and abs(x - s[0] - s[1] * y / 14) < 0.6 and 3 + n8(i * 9, 3) * 3 < y < 20 + n8(i * 9, 40) * 5:
            return "pale", n2(x, y) * 2, 0.62
    for x0 in (1, 23):
        if x0 <= x <= x0 + 17 and abs(y - (18 - (x - x0) * 0.6)) < 0.7:
            return "pale", 1, 0.62
    return None


paint("tally", 60, 28, tally)


# Claws: where each starts and ends, how far it slants, how wide it is, and where it skips off the brick.
CLAWS = ((20, 9, 44, 9, 1.5, 99), (29, 3, 55, 12, 2.3, 33), (39, 6, 50, 14, 2.0, 99), (47, 13, 36, 6, 1.2, 25))


def grease(x, y):
    """A dark band where a big animal's flank rubs, and the gouges of one paw dragged down through it."""
    for x0, top, foot, slant, wide, skip in CLAWS:
        if not top <= y <= foot or skip <= y < skip + 3:
            continue
        t = (y - top) / (foot - top)
        mid = x0 + slant * t * t + (n4(x0 * 3, y) - 0.5) * 1.6
        half = wide * (math.sin(math.pi * min(1, t * 0.8 + 0.12)) * 0.75 + 0.25) * (0.75 + 0.5 * n2(x0, y))
        if abs(x - mid) <= half:
            return "void", 0, 0.94
        if 0 < x - mid <= half + 1 and n2(x, y) > 0.35:
            return "raw", n4(x, y) * 2, 0.6
    edge = 1 - abs(y - 28 - (n8(x, 5) - 0.5) * 8) / (13 + n4(x, 30) * 5)
    end = min(1, x / 12, (71 - x) / 12)
    a = min(edge * 2, 1) * end * (0.6 + 0.4 * n4(x, y * 2))
    return None if a < 0.15 else ("grease", n4(x, y) * 2, round(a * 4) / 4 * 0.6)


paint("grease", 72, 60, grease)


def worn(x, y):
    """Paving that feet have rubbed smooth: palest along the middle of the way."""
    mid = 1 - abs(y - 32 - (n16(x, 3) - 0.5) * 10) / (21 + n8(x, 70) * 8)
    if mid <= 0 or n4(x, y) > mid * 1.6 + 0.25:
        return None
    return "pale", 0.4 + n8(x, y), round(min(1, mid * 1.5) * 4) / 4 * 0.2


paint("worn", 128, 64, worn)


def web(x, y):
    """A corner web. The corner is the top left. Rays from it, and threads that sag between them."""
    r, a = math.hypot(x, y), math.atan2(y, x) / (math.pi / 2)
    if r > 58 * (0.75 + 0.25 * math.sin(a * 9)):
        return None
    ray = min(abs(a - k) * r * 1.57 for k in (0.02, 0.2, 0.41, 0.6, 0.8, 0.98))
    turn = (a * 5) % 1
    ring = (r + 5 * math.sin(turn * math.pi)) % 9
    torn = n8(x, y) > 0.72 and r > 20
    if ray < 0.6 or (ring < 0.9 and not torn):
        return "web", n2(x, y) * 2, 0.55 if ray < 0.6 else 0.38
    return ("web", 0, 0.12) if r < 14 else None


paint("web", 60, 60, web)


def strand(x, y):
    """Three loose threads with dust hanging on them."""
    for mid, long in ((4, 44), (8, 30), (12, 52)):
        if y < long and abs(x - mid - math.sin(y / 7 + mid) * 1.3) < (1.2 if n4(mid * 7, y) > 0.66 else 0.6):
            return "web", n2(x, y) * 2, 0.55
    return None


paint("strand", 16, 56, strand)


def foam(x, y):
    """Scum that has gathered in still water: ragged patches, thickest in the middle, with holes in them."""
    r = math.hypot(x - 39.5, (y - 39.5) * 1.15)
    thick = n16(x + 5, y + 60) * 0.55 + n8(x, y) * 0.35 + n4(x, y) * 0.3 - r / 62
    if r > 38 or thick < 0.21 or n8(x + 50, y + 20) > 0.66 or n4(x + 30, y) > 0.78:
        return None
    return "foam", (thick - 0.21) * 7, 0.7 if thick > 0.32 else 0.42


paint("foam", 80, 80, foam)
paint("foam_line", 128, 16, lambda x, y: None if abs(y - 8 - math.sin(x / 11) * 2) > 1 + n8(x, 9) * 4 or n4(x, y) > 0.72 else ("foam", n2(x, y) * 2.5, 0.5))

paint("mud", 128, 64, lambda x, y: ("mud", 0.2 + n16(x, y) * 1.6 + n4(x, y * 2) * 1.2 + (n2(x, y) > 0.88)))
paint("bone", 32, 16, lambda x, y: ("bone", 0.3 + n4(x, y) * 1.8 + n2(x, y) * 0.8))
MAT = {}
_rnd = random.Random("mat")
for i in range(620):
    # Trodden stalks, laid every way and one over the other.
    x0, y0, a, step = _rnd.random() * 128, _rnd.random() * 96, _rnd.gauss(0, 0.7), 0.6 + (i / 620) * 2.4 + _rnd.random()
    for k in range(_rnd.randrange(5, 15)):
        MAT[int(x0 + k * math.cos(a)) % 128, int(y0 + k * math.sin(a)) % 96] = step
paint("mat", 128, 96, lambda x, y: ("mat", MAT.get((x, y), 0.7) + (n16(x, y) - 0.5) * 1.6))
BLOCKS = ((0, 0, 62, 30), (0, 30, 23, 63), (23, 30, 62, 63), (0, 63, 40, 96), (40, 63, 62, 96))


def old_wall(x, y):
    """Cut blocks behind fallen brick. The hole follows the brick courses, and its top and left edges throw a shade."""
    def open_at(x, y):
        course = y // 9
        left = 2 + (course % 2) * 6 + int(n8(course * 11, 3) * 8) - course * 0.4
        right = 59 - ((course + 1) % 2) * 6 - int(n8(course * 17, 50) * 8) + course * 0.4
        return y >= 5 + int(n8(x // 11 * 9, 20) * 2.6) * 9 - 9 and left <= x <= right
    if not open_at(x, y):
        return None
    if not (open_at(x - 3, y) and open_at(x, y - 4)):
        return "void", 1 if open_at(x - 1, y) and open_at(x, y - 2) else 0
    bx0, by0, bx1, by1 = next(b for b in BLOCKS if b[0] <= x < b[2] and b[1] <= y < b[3])
    if x == bx0 or y == by0:
        return "void", 1
    step = 1.7 + (n8(bx0 * 3 + by0, 9) - 0.5) * 1.5 + n8(x, y) * 1.1 + (n2(x, y) - 0.5) * 0.9
    if y - by0 == 1 or x - bx0 == 1:
        step += 1
    if by1 - y == 1 or bx1 - x == 1:
        step -= 1
    # Slanting tool marks, a few to a block.
    if (x + y * 2 + int(n8(bx0, by0) * 9)) % 17 == 0 and n4(x, y) > 0.6:
        step -= 0.9
    return "stone", step


paint("old_wall", 62, 96, old_wall)
img.save(HERE / "deep_atlas.png")
(HERE / "deep_regions.json").write_text(json.dumps(REGIONS), encoding="utf-8")
print(len(REGIONS), "regions, shelf", shelf)
