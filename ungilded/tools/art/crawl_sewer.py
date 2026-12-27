"""The sewer behind the crawl's last page, drawn by code on a locked palette at 180 px high.

The tunnel is a small ray cast: a vaulted brick passage with stone ribs, a walkway each side and a
channel, seen down its length. Every brick, arch stone and flag takes one flat step of the palette from
the lantern's light and its own depth, so the courses follow the curve and the light falls in steps.
The boys are small, deep in the passage and seen from behind, drawn below as rows of palette keys after their
walking sprites (friend_v3 and player_prologue, walk_back34). Their shadows are cast from the lantern's place.
Writes one PNG per parallax layer to assets/story/crawl/sewer and fails on any colour outside PAL.

Run from the ungilded folder: python tools/art/crawl_sewer.py [output folder] [flat picture]
"""
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "assets" / "story" / "crawl" / "sewer"

W, H = 560, 180          # the picture is 480 wide on screen; the rest covers the drift
COOL = ["#0c0a1f", "#141030", "#1e1840", "#271f4c", "#322d5b", "#44347a"]
WARM = ["#3f2748", "#5c3246", "#8a4a3a", "#b8683c", "#f0a050", "#ffd98a"]
WET = ["#0c0a1f", "#141538", "#1a1b42", "#242457", "#2c2b68", "#3a398a"]
CLOTH = ["#9c342d", "#5e2233", "#c9a58a", "#8f7a86", "#55508a", "#d98a5a", "#6b4a3c", "#a07a5c"]
PAL = COOL + WARM + WET + CLOTH
RGB = np.array([[int(c[i:i + 2], 16) for i in (1, 3, 5)] for c in PAL])
IDX = {c: i for i, c in enumerate(PAL)}

# The tunnel, in metres: x right, y up from the walkway, z away from the eye.
FOCAL, HORIZON, CENTRE = 170.0, 80.0, 280.0
EYE = 2.35
HALF, SPRING = 3.7, 1.55                 # half width, height the vault springs from
CHANNEL = (1.15, 2.75)                   # walkway edges either side of the water
WATER = -0.5
RIB_EVERY, RIB_LONG, RIB_IN = 3.4, 0.55, 0.38
RIB_FIRST = 7.0
FAR = 30.0
CUT = 17.4                               # past this rib the passage is its own, slower layer
FRIEND_AT, PLAYER_AT = (-0.42, 9.6), (-1.37, 9.2)     # x and z of each boy's feet
LANTERN = np.array([0.16, 1.1, 9.85])    # in the Friend's raised right hand, a little ahead of him


def hash01(*keys):
    v = np.zeros_like(np.asarray(keys[0], dtype=float))
    for k, key in enumerate(keys):
        v = v + np.asarray(key, dtype=float) * (12.9898 + 65.137 * k)
    return np.modf(np.abs(np.sin(v) * 43758.5453))[0]


def cast():
    """March every pixel's ray down the passage. Returns the hit's surface, position, normal and block id."""
    px, py = np.meshgrid(np.arange(W) + 0.5, np.arange(H) + 0.5)
    dx, dy = (px - CENTRE) / FOCAL, (HORIZON - py) / FOCAL
    kind = np.zeros((H, W), int)         # 0 none, 1 wall, 2 rib face, 3 rib underside, 4 walkway, 5 water, 6 kerb side
    depth = np.full((H, W), FAR)
    for z in np.arange(1.2, FAR, 0.02):
        open_ = kind == 0
        x, y = dx * z, EYE + dy * z
        phase = (z - RIB_FIRST) % RIB_EVERY if z >= RIB_FIRST - 0.01 else 99.0
        rib = phase < RIB_LONG
        half = HALF - (RIB_IN if rib else 0)
        up = np.maximum(y - SPRING, 0)
        outside = np.hypot(x, up) > half
        channel = (x > CHANNEL[0]) & (x < CHANNEL[1])
        hits = [(outside, (2 if rib and phase < 0.03 else 3 if rib else 1)),
                ((y < 0) & ~channel, 4), (channel & (y < WATER), 5)]
        for mask, k in hits:
            new = open_ & mask & (kind == 0)
            if k == 4:
                # A ray that was over the channel a step ago meets the kerb's side, not its top.
                before = dx * (z - 0.02)
                side = new & (before > CHANNEL[0]) & (before < CHANNEL[1]) & (EYE + dy * (z - 0.02) < 0)
                kind[side], depth[side] = 6, z
                new &= ~side
            kind[new], depth[new] = k, z
    x, y = dx * depth, EYE + dy * depth
    return kind, x, y, depth


def blocks(kind, x, y, z):
    """The brick, arch stone or flag each pixel belongs to: its id, centre and normal."""
    up = np.maximum(y - SPRING, 0)
    angle = np.where(y > SPRING, np.arctan2(up, np.abs(x)), 0)
    # Distance along the wall from the floor, over the vault to the crown.
    run = np.where(y > SPRING, SPRING + angle * HALF, y)
    side = np.where(x < 0, 0, 1)
    a, b = np.zeros_like(x), np.zeros_like(x)
    cx, cy, cz = x.copy(), y.copy(), z.copy()
    nx, ny, nz = np.zeros_like(x), np.zeros_like(x), np.zeros_like(x)

    def on_wall(s, radius):
        t = np.maximum(s - SPRING, 0) / HALF
        sign = np.where(x < 0, -1, 1)
        return sign * radius * np.cos(t), np.minimum(s, SPRING) + radius * np.sin(t), t, sign

    # Walls: courses that run away from us, broken joints. Bricks grow with depth so none is under ~3 px.
    lod = np.select([z < 7.6, z < 11], [1, 2], 4)
    course, long_ = 0.235 * lod, 0.62 * lod
    ca = np.floor(run / course)
    cb = np.floor(z / long_ + (ca % 2) * 0.5)
    m = kind == 1
    wx, wy, t, sign = on_wall((ca + 0.5) * course, HALF)
    a, b = np.where(m, ca + 100 * lod, a), np.where(m, cb, b)
    cx, cy, cz = np.where(m, wx, cx), np.where(m, wy, cy), np.where(m, (cb + 0.5 - (ca % 2) * 0.5) * long_, cz)
    nx, ny = np.where(m, -sign * np.cos(t), nx), np.where(m, -np.sin(t), ny)

    # Ribs: arch stones of one size, a keystone at the crown, pilaster blocks below the spring.
    inner = HALF - RIB_IN
    stones = 9
    sa = np.where(y > SPRING, np.floor(np.arctan2(up, x) / np.pi * (2 * stones + 1)), 50 + np.floor(y / 0.52) + 60 * side)
    m = (kind == 2) | (kind == 3)
    rib = np.floor((z - RIB_FIRST) / RIB_EVERY)
    mid = np.where(y > SPRING, (sa + 0.5) / (2 * stones + 1) * np.pi, np.where(x < 0, np.pi, 0))
    a, b = np.where(m, 1000 + sa, a), np.where(m, rib * 2 + (kind == 3), b)
    cx = np.where(m, inner * np.cos(mid), cx)
    cy = np.where(m, np.where(y > SPRING, SPRING + inner * np.sin(mid), (np.floor(y / 0.52) + 0.5) * 0.52), cy)
    nz = np.where(kind == 2, -1.0, nz)
    m = kind == 3
    nx, ny = np.where(m, -np.cos(mid), nx), np.where(m, -np.sin(mid), ny)

    # Walkway flags: rows across the walk, with a kerb of its own stones along the water.
    kerb = np.minimum(np.abs(x - CHANNEL[0]), np.abs(x - CHANNEL[1])) < 0.26
    fz = np.floor(z / 0.95)
    fx = np.floor(x / 0.98 + (fz % 2) * 0.5)
    m = (kind == 4) & ~kerb
    a, b = np.where(m, 2000 + fx, a), np.where(m, fz, b)
    cx, cz = np.where(m, (fx + 0.5 - (fz % 2) * 0.5) * 0.98, cx), np.where(m, (fz + 0.5) * 0.95, cz)
    m = ((kind == 4) & kerb) | (kind == 6)
    kz = np.floor(z / 0.7)
    a, b = np.where(m, 3000 + side + 10 * (kind == 6), a), np.where(m, kz, b)
    cz = np.where(m, (kz + 0.5) * 0.7, cz)
    ny = np.where(kind == 4, 1.0, ny)
    nx = np.where(kind == 6, np.where(x < sum(CHANNEL) / 2, 1.0, -1.0), nx)
    return a, b, (cx, cy, cz), (nx, ny, nz)


def light(centre, normal, power):
    """Lantern light on each block, 0 to about 1."""
    d = [LANTERN[k] - centre[k] for k in range(3)]
    far = np.sqrt(sum(v * v for v in d))
    face = sum(d[k] * normal[k] for k in range(3)) / np.maximum(far, 0.01)
    # Gold is kept for the lantern itself, so no stone reaches the last step.
    return np.minimum(1.2 * power * np.clip(0.3 + 0.7 * face, 0, 1) / (1 + (far / 2.1) ** 2.6), 0.56)


# A boy as upright posts for the shadow: x offset, z offset, radius, from height, to height.
BODY = [(-0.11, -0.12, 0.09, 0, 0.75), (0.12, 0.12, 0.09, 0, 0.75), (0, 0, 0.22, 0.7, 1.3), (0, 0, 0.17, 1.3, 1.7)]


def shaded():
    """How much lantern light is left on the walkway where a line to the lantern passes through one of the boys.
    A shadow is deep near the feet, half as deep further off, and gone past 2.6 m."""
    kind, x, y, z = GEOMETRY
    dx, dy, dz = LANTERN[0] - x, LANTERN[1] - y, LANTERN[2] - z
    left = np.ones((H, W))
    for bx, bz in (FRIEND_AT, PLAYER_AT):
        for ox, oz, radius, low, high in BODY:
            t = np.clip(((bx + ox - x) * dx + (bz + oz - z) * dz) / np.maximum(dx * dx + dz * dz, 1e-6), 0, 1)
            near = np.hypot(x + dx * t - bx - ox, z + dz * t - bz - oz)
            hit = (kind == 4) & (near < radius) & (y + dy * t >= low - 0.02) & (y + dy * t <= high)
            away = np.hypot(x - bx, z - bz)
            left = np.where(hit, np.minimum(left, np.select([away < 1.3, away < 2.6], [0.12, 0.5], 1)), left)
    return left


# Lantern light at which each step starts, past the cool ones.
WARM_FROM = (0.095, 0.15, 0.235, 0.40, 0.66)


def tone(level, ambient):
    """Palette index for a block: cool steps from the ambient, warm ones once the lantern wins."""
    cool = np.clip(np.round(ambient + level * 22), 0, 4).astype(int)
    out = np.array([IDX[c] for c in COOL])[cool]
    for step, start in zip(WARM[:5], WARM_FROM):
        out = np.where(level >= start, IDX[step], out)
    return out


DARKER = {IDX[c]: IDX[d] for c, d in zip(COOL[1:] + WARM[:5], COOL[:-1] + ["#271f4c"] + WARM[:4])}
DARKER[IDX["#3f2748"]] = IDX["#271f4c"]


def tunnel(power=1.0):
    kind, x, y, z = GEOMETRY
    a, b, centre, normal = BLOCKS
    lit = light(centre, normal, power)
    rough = hash01(a, b)
    ambient = np.clip(2.35 - z * 0.13, 0, 2.2) + (rough - 0.5) * np.where((kind == 2) | (kind == 3), 0.6, 0.85)
    ambient += np.where(kind == 2, 0.5, 0) + np.where(kind == 4, 0.35, 0) - np.where(kind == 6, 0.8, 0)
    level = shaded() * lit * (0.86 + 0.28 * rough)
    img = tone(level, ambient)

    # Joints: the lower or right pixel wherever two blocks meet, one step darker than its block.
    ident = a * 7919 + b * 104729
    seam = np.zeros_like(kind, bool)
    seam[1:, :] |= ident[1:, :] != ident[:-1, :]
    seam[:, 1:] |= ident[:, 1:] != ident[:, :-1]
    dark = np.vectorize(lambda i: DARKER.get(i, 0))(img)
    img = np.where(seam, dark, img)

    # Water: near black, with the shape of the light broken into dashes.
    water = kind == 5
    py, px = np.mgrid[0:H, 0:W]
    row = hash01(py, np.floor((px + (py % 5) * 7) / 11))
    img = np.where(water, IDX["#141538"], img)
    img = np.where(water & (z > 6 + 4.5 * row), IDX["#0c0a1f"], img)
    img = np.where(water & (row > 0.86) & (z < 9), IDX["#1a1b42"], img)
    img[kind == 0] = IDX["#0c0a1f"]
    return img


def dashes(rng, spots, colours):
    """Short level strokes on the water, for the glints that come and go."""
    kind, _, _, z = GEOMETRY
    im = np.full((H, W), -1)
    for x0, y0, w in spots:
        c = IDX[rng.choice(colours)]
        for x in range(x0, x0 + w):
            if 0 <= x < W and 0 <= y0 < H and kind[y0, x] == 5:
                im[y0, x] = c
    return im


def reflection(rng):
    """The lantern in the water: strokes on the side nearest it, brightest beside the boys and gone further on."""
    spots = []
    for y in range(117, 160):
        z = (EYE - WATER) * FOCAL / (y - HORIZON)
        edge = CENTRE + CHANNEL[0] / z * FOCAL
        if rng.random() < 0.66 - (y - 117) / 80:
            w = rng.randint(2, 4 + (y - 117) // 8)
            hot = ("#f0a050", "#b8683c", "#b8683c", "#8a4a3a") if y < 132 else ("#b8683c", "#8a4a3a") if y < 146 else ("#8a4a3a", "#5c3246")
            spots.append((int(edge) + 4 + (y - 117) // 9 + rng.randint(-1, 3), y, w, hot))
    im = np.full((H, W), -1)
    for x, y, w, hot in spots:
        one = dashes(rng, [(x, y, w)], hot)
        im = np.where(one >= 0, one, im)
    return im


def at(x, y, z):
    return int(round(CENTRE + x / z * FOCAL)), int(round(HORIZON - (y - EYE) / z * FOCAL))


# One letter per colour for the rows below.
KEY = {"R": "#9c342d", "r": "#5e2233", "S": "#d98a5a", "C": "#c9a58a", "G": "#8f7a86", "V": "#55508a", "B": "#6b4a3c",
       "T": "#a07a5c", "P": "#3f2748", "W": "#5c3246", "U": "#8a4a3a", "A": "#b8683c", "O": "#f0a050", "Y": "#ffd98a",
       "K": "#1e1840", "N": "#271f4c", "k": "#0c0a1f"}

# Each boy's walking step from behind. The light is on his right.
FRIEND_ROWS = [
    ".......R..R.........",
    "....RR.RRRR.RR......",
    ".....RRRRRRRRR......",
    "...RRRRRRRRRRR......",
    "....RRRRRRRRRRR.....",
    "...RRrRRRRRRRR......",
    ".....rrrrRRRSR...SS.",
    ".....rrrrrrRSS...SS.",
    ".....rrrrrrrSS..CC..",
    "......rrrrrSS..CCC..",
    ".......WSSSS..GCC...",
    "....GGGCCCCBCCCC....",
    "...GGGWBBBTKCCC.....",
    "..VGGPWBBBKTC.......",
    "..VGG.WBBKBBT.......",
    ".VGG..WBKBBBT.......",
    ".VGG..WKBBBBT.......",
    ".VVG..PBBBBBT.......",
    "..US..KKKKKOU.......",
    "......NNNPPPU.......",
    "......NNNPPPU.......",
    ".....NNNK.NPU.......",
    ".....NNP..NPU.......",
    ".....NNP..NPU.......",
    ".....WBBU.WBT.......",
    "....PWBU..PBT.......",
    "....PWBU..PBT.......",
    "....PWBU..KKKK......",
    "...PWBBU............",
    "...KKKKK............",
]
FRIEND_FOOT, FRIEND_HAND = (8, 29), (18, 8)

PLAYER_ROWS = [
    "........B..........",
    "........BB.........",
    "....BBBBBBB........",
    "...BBBBBBBBB.......",
    "..BBBBBBBBBBT......",
    "..BBBBBBBBBBT......",
    "..PBBBBBBBBBBT.....",
    "..PPBBBBBBBBB......",
    "...PPPPPPPBBS......",
    "...PPPPPPPPSS......",
    "....PPPPPPPSS......",
    "...G.PPPPPPS.......",
    "..GUBBVPBBU.TTC....",
    ".GUBBWVPWBBUTTTC...",
    ".VUBBWVPWBBUNTTC...",
    ".VUBGWVPWGBUNTTC...",
    "..UBBWVPWBBUNTTC...",
    "..UBBWVPWBBUNTTC...",
    "..UBBWVPWBBUNTTC...",
    "..UBGWVPWGBUNSS....",
    "...UBWVPWBU.PSS....",
    "..C.UBVPBU.NPS.....",
    ".CG..NNNNNPPU......",
    ".....NNN.NPPU......",
    ".....NNN..NPU......",
    ".....WBU..NPU......",
    ".....PBU..WBBT.....",
    ".....PBU..WBT......",
    ".....KKK..PBT......",
    "..........PBBT.....",
    "..........KKKK.....",
]
PLAYER_FOOT = (9, 30)

LANTERN_ROWS = ["..A..", ".A.A.", "PPPPP", "AOYOA", "OYYYO", "OYYYO", "AOYOA", "PPPPP"]


def draw(im, rows, x, y):
    for j, row in enumerate(rows):
        for i, key in enumerate(row):
            if key != ".":
                im[y + j, x + i] = IDX[KEY[key]]


def boys():
    im = np.full((H, W), -1)
    fx, fy = at(FRIEND_AT[0], 0, FRIEND_AT[1])
    fx, fy = fx - FRIEND_FOOT[0], fy - FRIEND_FOOT[1]
    px, py = at(PLAYER_AT[0], 0, PLAYER_AT[1])
    lamp = (fx + FRIEND_HAND[0] - 2, fy + FRIEND_HAND[1])
    flame = (lamp[0] + 2, lamp[1] + 4.5)
    # The glow in the damp air: two flat rings behind the lantern.
    gy, gx = np.mgrid[0:H, 0:W]
    far = np.hypot(gx - flame[0], gy - flame[1])
    dark = GEOMETRY[3] > 11
    im[dark & (far < 7.6)] = IDX["#3f2748"]
    im[dark & (far < 5.4)] = IDX["#5c3246"]
    draw(im, PLAYER_ROWS, px - PLAYER_FOOT[0], py - PLAYER_FOOT[1])
    draw(im, FRIEND_ROWS, fx, fy)
    draw(im, LANTERN_ROWS, *lamp)
    return im, flame


def wear(img):
    """Quiet marks on the near walkway: cracks, a damp patch and a puddle, all in the cool steps."""
    kind, x, _, z = GEOMETRY
    walk = kind == 4
    edge = 0.16 * np.sin(x * 7 + z * 3) + 0.1 * np.sin(z * 9 - x * 4)
    damp = walk & (np.hypot((x + 2.3) / 0.95, (z - 6.0) / 1.15) + edge < 1)
    img[damp] = np.vectorize(lambda i: DARKER.get(i, 0))(img[damp])
    pool = np.hypot((x + 2.2) / 0.62, (z - 5.75) / 0.6) + edge * 0.7
    img[walk & (pool < 1)] = IDX["#141538"]
    img[walk & (pool < 1) & (pool > 0.78) & (z > 5.75)] = IDX["#242457"]
    for y0, x0, n in ((149, 208, 7), (152, 203, 5)):
        for i in range(n):
            if pool[y0, x0 + i] < 0.8 and walk[y0, x0 + i]:
                img[y0, x0 + i] = IDX["#3a398a"]
    for path in ([(0.35, 4.3), (0.2, 4.75), (0.38, 5.0), (0.22, 5.5)], [(0.2, 4.75), (-0.08, 4.95)],
                 [(-1.0, 6.9), (-0.8, 6.5), (-0.95, 6.2)], [(3.05, 4.6), (3.2, 5.0), (3.1, 5.4)]):
        line = Image.new("1", (W, H))
        ImageDraw.Draw(line).line([at(a, 0, b) for a, b in path], fill=1)
        m = np.array(line) & walk
        img[m] = IDX["#141030"]


def fore():
    """The nearest arch, in shadow, cut by the frame: a ring of long stones, hanging weed and a broken grate."""
    rng = random.Random(4)
    im = Image.new("P", (W, H), 0)
    d = ImageDraw.Draw(im)
    body, joint, edge = 1, 2, 3
    cx, cy, r, ring = 286, 150, 186, 20
    py, px = np.mgrid[0:H, 0:W]
    dist = np.where(py < cy, np.hypot((px - cx) / 1.06, py - cy), np.abs(px - cx) / 1.06)
    mask = dist > r
    arr = np.where(mask, body, 0)
    ang = np.arctan2(np.maximum(cy - py, 0), (px - cx) / 1.06)
    stone = np.where(py < cy, np.floor(ang / np.pi * 33), 40 + np.floor((py - cy) / 17))
    inring = mask & (dist < r + ring)
    seam = np.zeros_like(mask)
    seam[1:, :] |= stone[1:, :] != stone[:-1, :]
    seam[:, 1:] |= stone[:, 1:] != stone[:, :-1]
    arr = np.where(inring & seam, joint, arr)
    arr = np.where(mask & (dist >= r + ring) & (dist < r + ring + 1.2), joint, arr)
    arr = np.where(mask & (dist < r + 1.2), edge, arr)
    # Brick courses on the wall past the ring.
    course = np.floor(py / 11)
    brick = np.floor((px + (course % 2) * 13) / 26)
    keep = hash01(course, brick) > 0.45
    bs = np.zeros_like(mask)
    bs[1:, :] |= course[1:, :] != course[:-1, :]
    bs[:, 1:] |= brick[:, 1:] != brick[:, :-1]
    arr = np.where(mask & (dist >= r + ring + 2) & bs & keep, joint, arr)
    im = Image.fromarray(arr.astype("uint8"), "P")
    d = ImageDraw.Draw(im)
    # Weed hanging from the ring in clumps, the longest strands in the middle, with a leaf every few pixels.
    for x, long_, wide in ((174, 40, 10), (196, 19, 6), (349, 22, 7), (373, 46, 11)):
        for k in range(-wide, wide + 1, 2):
            n = int(long_ * (1 - abs(k) / (wide + 2)) * rng.uniform(0.7, 1.05))
            top = int(cy - np.sqrt(max(0, r * r - ((x + k - cx) / 1.06) ** 2)))
            turn = rng.randint(0, 9)
            for j in range(-3, n):
                sx = x + k + ((j + turn) // 6) % 2
                d.point((sx, top + j), fill=body)
                if j > 2 and (j + turn) % 4 < 2 and j < n - 2:
                    d.point((sx + (1 if (j + turn) % 8 < 4 else -1), top + j), fill=body)
    out = np.array(im).astype(int)
    table = np.array([-1, IDX["#0c0a1f"], IDX["#141030"], IDX["#1e1840"]])
    return table[out]


def save(name, art):
    im = np.zeros((H, W, 4), "uint8")
    solid = art >= 0
    im[solid, :3] = RGB[art[solid]]
    im[solid, 3] = 255
    Image.fromarray(im).save(OUT / f"{name}.png")
    return im


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    kind, _, _, z = GEOMETRY
    whole = tunnel()
    deep = np.where(z >= CUT, whole, IDX["#0c0a1f"])
    figures, _ = boys()
    low = tunnel(0.86)
    wear(whole)
    wear(low)
    walls = np.where(z >= CUT, -1, whole)
    # The flicker only reaches the stones around the lantern.
    centre = BLOCKS[2]
    near = np.sqrt(sum((centre[k] - LANTERN[k]) ** 2 for k in range(3))) < 4.2
    flicker = np.where((low != whole) & near & (z < CUT), low, -1)
    glint_a, glint_b = reflection(random.Random(3)), reflection(random.Random(8))
    layers = [("deep", deep), ("tunnel", walls), ("dim", flicker), ("glint_a", glint_a), ("glint_b", glint_b),
              ("boys", figures), ("fore", fore())]
    flat = np.zeros((H, W, 4), "uint8")
    allowed = {tuple(c) for c in RGB}
    for name, art in layers:
        im = save(name, art)
        used = {tuple(c) for c in im[im[..., 3] > 0][:, :3]}
        if used - allowed or set(np.unique(im[..., 3])) - {0, 255}:
            raise SystemExit(f"{name}: off-palette {used - allowed}")
        if name not in ("dim", "glint_b"):
            flat = np.where(im[..., 3:] > 0, im, flat)
    print("palette ok,", len({tuple(c) for c in flat[..., :3].reshape(-1, 3)}), "colours of", len(set(PAL)))
    return flat


GEOMETRY = cast()
BLOCKS = blocks(*GEOMETRY)
if __name__ == "__main__":
    picture = main()
    if len(sys.argv) > 2:
        Image.fromarray(picture[:, 40:520, :3]).save(sys.argv[2])
