"""Paint the atlas of the sewer's room details, 64 pixels to a metre.

    python tools/art/sewer_details/draw_atlas.py

It starts from the lower ward household atlas (its painted regions keep their places) and adds the sewer's own below:
gilt, lime, wet wood, gnawed brick and the flat marks, which have holes in their edges. REGIONS goes to regions.json.
"""
import json
import random
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parent
WARD = HERE.parent / "lower_ward" / "household"
R = {
    "gilt": "2e2110 5a3f1a 8a6426 b58a3c d8b566",
    "lime": "374350 435162 516075 61728c",
    "lye": "3a4038 4d564a 646d5e",
    "wet": "1c1814 30281f 463a2b 5e4e39 77654b",
    "brick": "241917 35231f 482f29 5b3c33 6e4a3d",
    "hole": "050505 0b0908",
    "iron": "1a1c21 282b31 3a3e45",
}
R = {k: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in v.split()] for k, v in R.items()}
REGIONS = json.loads((WARD / "regions.json").read_text(encoding="utf-8"))
img = Image.open(WARD / "atlas.png").convert("RGBA")
W, H = img.size
px = img.load()
shelf = [0, max(v[1] + v[3] for v in REGIONS.values()), 0]


def paint(name, w, h, f):
    """f(x, y) gives (ramp, step), or None for a hole."""
    if shelf[0] + w > W:
        shelf[0], shelf[1], shelf[2] = 0, shelf[1] + shelf[2], 0
    ox, oy = shelf[0], shelf[1]
    REGIONS[name] = [ox, oy, w, h]
    shelf[0] += w
    shelf[2] = max(shelf[2], h)
    assert oy + h <= H, name
    for y in range(h):
        for x in range(w):
            got = f(x, y)
            px[ox + x, oy + y] = (0, 0, 0, 0) if got is None else R[got[0]][max(0, min(len(R[got[0]]) - 1, int(got[1])))] + (255,)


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


n2, n4, n8 = noise("two", 2), noise("four", 4), noise("eight", 8)

# Leaf rubbed down to the red ground in places, with a carved bead every fourth pixel.
paint("gilt", 48, 8, lambda x, y: ("brick", 2) if n4(x, y) > 0.8 else ("gilt", 4 if y in (1, 2) else 1 if y > 5 else 3 if x % 4 else 2))
paint("gilt_side", 48, 8, lambda x, y: ("gilt", 1 + n4(x, y) * 1.6))
paint("wet_wood", 64, 32, lambda x, y: ("wet", 0.8 + n8(x // 2, y * 2) * 2.6 + (y % 8 == 0) * -1 + (n4(x, y) > 0.8)))
paint("wet_bark", 64, 16, lambda x, y: ("wet", 0.6 + n4(x // 2, y * 2) * 3))
paint("chip", 16, 16, lambda x, y: ("brick", 1.6 + n4(x, y) * 2.6))


def sieve(x, y):
    """Woven wire: a pixel of wire every third, holes between."""
    return ("iron", 2) if x % 3 == 0 or y % 3 == 0 else None


paint("wire", 32, 32, sieve)


def lye(x, y):
    """Runs from one outlet at the top: narrow streaks, each with its own length, thinning to single pixels."""
    lane = x // 2
    off = abs(x - 19.5)
    depth = (92 - off * 3.4) * (0.45 + 0.75 * n2(lane * 7, 5))
    if y > depth or off > 3 + y * 0.35 or n2(lane * 5, 40) < off * 0.035:
        return None
    if y > depth * 0.7 and x % 2:
        return None
    return "lye", 2.6 - y / depth * 1.6 - off * 0.08 + (n4(lane * 5, y // 5) > 0.6) * 0.7


paint("lye_stain", 40, 92, lye)


# Rows of the picture that lie on the pier's mortar, from its top at 1.22 m. The picture is made for that one wall.
JOINTS = (2, 11, 23, 31, 40, 49, 58)


# Runs of lime: middle, half width at the top and length, in pixels.
RUNS = ((4, 1.6, 13), (8.5, 2.6, 34), (14, 3.4, 57), (19.5, 2.4, 19), (23.5, 2.6, 41), (28, 1.4, 9))


def lime_wall(x, y):
    """Lime that weeps out of the top joint in runs of their own length, wider where they cross mortar, broken over brick."""
    joint = min(abs(y - j) for j in JOINTS) <= 0.5
    if y in (2, 3) and n2(x * 2, y) > 0.25 + abs(x - 15) * 0.02:
        return "lime", 2.2 + n4(x, y)
    if y < 2:
        return None
    best = 0
    for mid, half, long in RUNS:
        down = (y - 2) / long
        wide = half * (1 - 0.65 * down) + (1.6 if joint else 0) + (n4(x + mid * 3, y) - 0.5) * 2
        off = abs(x - mid - (n8(int(mid) * 5, y) - 0.5) * 3)
        if down <= 1 and off <= wide:
            best = max(best, 1.1 - 0.7 * down - 0.25 * off / max(wide, 0.5))
    if best <= 0 or n4(x, y // 2) * 0.6 + n2(x, y // 3) * 0.4 > best + 0.1:
        return None
    return "lime", 0.6 + 2.5 * best + (n4(x + 40, y // 2) - 0.5) * 1.4


def lime_floor(x, y):
    """The same lime on the flags, whole at the wall's foot and broken at its edge. The wall is along the top."""
    far = abs(x - 15 - (n8(9, y) - 0.5) * 6) / 14.5 + y / (6 + 11 * n4(x, 20))
    if far > 1 or n2(x, y) * 0.5 + n4(x, y) * 0.5 > 1.15 - far * 0.7:
        return None
    return "lime", 2.6 - far * 1.7 + (n4(x + 30, y + 30) - 0.5) * 1.6


paint("lime_wall", 32, 60, lime_wall)
paint("lime_floor", 32, 18, lime_floor)


def hole(x, y):
    """A gnawed gap at the foot of a wall: dark inside, broken brick along its edge."""
    cx = (x - 15.5) / (12.5 + n2(x, 3) * 2.4)
    cy = (19 - y) / (15.0 + n2(x * 3, 9) * 3.5)
    d = (cx * cx + cy * cy) ** 0.5
    if d < 0.8:
        return "hole", d * 1.6
    if d < 1.02:
        return "brick", 0.5 + n2(x, y) * 1.2 + (y < 8)
    return None


paint("rat_gap", 32, 20, hole)
img.save(HERE / "atlas.png")
(HERE / "regions.json").write_text(json.dumps(REGIONS, indent=1), encoding="utf-8")
print(len(REGIONS), "regions, shelf", shelf)
