"""Paint the atlas of the lower ward's stone and brick buildings, 64 pixels to a metre.

    python tools/art/lower_ward/stone/draw_atlas.py

Every colour is in RAMPS, the table in design/world/lower_ward/REFERENCES.md. The painters are the timber atlas's own,
so timber, plaster, slate and glass match. Dirt is painted here, because the see-through shader does not read vertex colours.
Writes atlas.png, atlas_view.png and regions.json for build_stone.gd.
"""
import json
import math
import random
from pathlib import Path

from PIL import Image

import lettering

HERE = Path(__file__).parent
SIZE = 512
RAMPS = {
    # The older wall in house D, a little lighter and warmer than the house. Not on the table, for the same reason.
    "old": "1d1c1b 2a2826 383634 45423e 514d48",
    # The foot of both, a little warmer and darker. Not on the table either.
    "footing": "1b1a18 23221f 2c2a28 353230 3d3a36",
    # The outer wall and the wide stair. These greys are not on the ward's table: every grey there turns blue, green or mauve in the game's light.
    "city": "1b1c1d 262728 313233 3c3d3e 484846",
    # The table's damp stone with an iron grey for its lightest step, because the stone's own turns teal in the ward's light.
    "hall": "12171a 1a2124 242c2f 30393b 3a3e45",
    "stone": "12171a 1a2124 242c2f 30393b 3e4847",
    "slate": "181b24 20242f 2a2f3b 353b48 424956",
    "wood": "1c1613 2b211b 3d3026 504032 645240",
    "brick": "241917 35231f 482f29 5b3c33 6e4a3d",
    "plaster": "3f372f 51473c 63584a 756959",
    "iron": "1a1c21 282b31 3a3e45",
    "copper": "30211a 453024 5c4231 704c25 916e46",
    "cloth": "353034 4a4447 625a59 7c7370",
    "lamp": "e0641a ffa53a ffe08a",
    "moss": "090b04 141b0b 1f2815 2c3a20",
}
RAMPS = {k: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in v.split()] for k, v in RAMPS.items()}
REGIONS = {}
img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
px = img.load()
# Where each picture lies in the atlas.
PLACE = {
    "stone_a": (0, 0),
    "stone_b": (64, 0),
    "wall_big_b": (128, 0),
    "stone_foot_a": (192, 0),
    "stone_foot_b": (256, 0),
    "stone_shade_a": (320, 0),
    "stone_shade_b": (384, 0),
    "trim": (448, 0),
    "hall_a": (0, 64),
    "hall_b": (64, 64),
    "hall_c": (128, 64),
    "hall_foot_a": (192, 64),
    "hall_foot_b": (256, 64),
    "old_top": (320, 64),
    "old_low": (240, 392),
    "coping": (384, 484),
    "riser": (384, 496),
    "nose": (0, 503),
    "hide": (448, 64),
    "furnace": (480, 64),
    "king": (288, 484),
    "skin": (186, 402),
    "furnace_floor": (432, 372),
    "brick_a": (0, 128),
    "brick_b": (64, 128),
    "brick_light_a": (128, 128),
    "brick_light_b": (192, 128),
    "wall_a": (256, 128),
    "wall_b": (320, 128),
    "wall_c": (384, 128),
    "wall_foot": (448, 128),
    "beam": (0, 192),
    "beam_dark": (128, 192),
    "plaster_a": (256, 192),
    "plaster_b": (320, 192),
    "iron": (384, 192),
    "copper": (384, 224),
    "slate_a": (0, 256),
    "slate_b": (64, 256),
    "slate_c": (128, 256),
    "dark_boards_a": (192, 256),
    "dark_boards_b": (256, 256),
    "boards_a": (320, 256),
    "boards_b": (384, 256),
    "boards_soot_a": (448, 256),
    "dark_arch": (0, 320),
    "dim_arch": (36, 320),
    "door": (72, 320),
    "arch_frame": (192, 320),
    "lit_arch_a": (240, 320),
    "lit_arch_b": (276, 320),
    "case_frame": (312, 320),
    "pane_lit": (368, 320),
    "pane_dim": (408, 320),
    "coal": (448, 320),
    "lantern": (480, 320),
    "dark": (496, 320),
    "sack": (480, 352),
    "rag": (448, 352),
    "tin_a": (0, 420),
    "tin_b": (64, 420),
    "wall_big_a": (128, 420),
    "step": (192, 420),
    "plaster_light_a": (256, 420),
    "plaster_light_b": (320, 420),
    "pier": (384, 420),
    "trim_dark": (448, 420),
    "trim_wall": (448, 384),
    "soot_1": (0, 484),
    "soot_2": (96, 484),
    "soot_3": (192, 484),
    "earth": (138, 320),
    "moss": (138, 370),
    "rock": (0, 393),
    "deep": (368, 372),
}


def paint(name, w, h, f):
    """f(x, y) gives (ramp, step); a step is held to its ramp."""
    ox, oy = PLACE[name]
    for other, (a, b, c, d) in REGIONS.items():
        assert ox >= a + c or oy >= b + d or ox + w <= a or oy + h <= b, (name, other)
    REGIONS[name] = [ox, oy, w, h]
    for y in range(h):
        for x in range(w):
            ramp, step = f(x, y)
            r = RAMPS[ramp]
            px[ox + x, oy + y] = r[max(0, min(len(r) - 1, math.floor(step)))] + (255,)


def noise(seed, cell, w=64, h=64):
    """Wrapping value noise, 0..1."""
    rnd = random.Random(str(seed))
    nx, ny = max(1, w // cell), max(1, h // cell)
    g = [[rnd.random() for _ in range(nx)] for _ in range(ny)]

    def at(x, y):
        fx, fy = x / cell, y / cell
        i, j = math.floor(fx), math.floor(fy)
        u, v = fx - i, fy - j
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        a, b = g[j % ny][i % nx], g[j % ny][(i + 1) % nx]
        c, d = g[(j + 1) % ny][i % nx], g[(j + 1) % ny][(i + 1) % nx]
        return (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v
    return at


def dirt(y, x, edge, deep=22):
    """Steps to take off near the foot of a wall, with a ragged upper line."""
    d = 63 - y + (edge(x, 0) - 0.5) * 18
    return 1.7 if d < deep * 0.35 else 0.9 if d < deep else 0.0


def cells(rows, seed, variant):
    """Which stone owns each pixel. A stone over the tile's edge is the same in every variant, so variants join."""
    own = {}
    y0 = 0
    for r, (high, widths) in enumerate(rows):
        x0 = (r * 23 + 9) % 64
        for k, wide in enumerate(widths):
            over = x0 % 64 + wide > 64
            rnd = random.Random(f"{seed}{r}{k}{'' if over else variant}")
            tone = rnd.uniform(-0.8, 0.8)
            nick = [rnd.random() < 0.6 for _ in range(4)]
            for y in range(high):
                for x in range(wide):
                    own[(x0 + x) % 64, y0 + y] = (x, y, wide, high, tone, nick)
            x0 += wide
        y0 += high
    return own


def stones(name, ramp, rows, base, variant="", foot=False, rough=0.9, round_=False, high=64, patch=1.3, lush=0.62):
    own = cells(rows, ramp + str(rows), variant)
    broad, small, edge = noise(ramp + "n", 16), noise(ramp + "s", 4), noise(ramp + "e", 8)

    tile = high

    def f(x, y):
        a, b, wide, high, tone, nick = own[x, y]
        off = dirt(y, x, edge) if foot else 0
        right, low = a >= wide - 1, b >= high - 1
        corner = [(a < 2 and b < 1), (a > wide - 4 and b < 1), (a < 2 and b > high - 3), (a > wide - 4 and b > high - 3)]
        if round_:
            u, v = abs(a - (wide - 2) / 2) / (wide / 2 - 0.4), abs(b - (high - 2) / 2) / (high / 2 - 0.4)
            if u ** 3 + v ** 3 > 0.98 + tone * 0.12:
                return ramp, 0
        if right or low or any(c and n for c, n in zip(corner, nick)):
            return ramp, 0
        s = base + tone + (broad(x, y) - 0.5) * patch + (small(x, y) - 0.5) * rough
        if b == 0 or (b == 1 and a < wide * 0.6):
            s += 0.9
        elif b == high - 2:
            s -= 0.8
        if foot and y > 34 and broad(x + 13, y) > lush and small(x, y + 5) > 0.35:
            return "moss", 1.6 + small(x, y) * 1.8
        return ramp, max(0.6, s - off)
    paint(name, 64, tile, f)


def boards(name, widths, base, variant="", foot=False, across=False, gaps=0.0, worn=1.0, high=64, soot=False):
    """Planks side by side, upright unless across. They have knots, nails, splits and short joins."""
    rnd = random.Random("boards" + name)
    owner, tone, cut, dark = [], [], [], []
    for k, w in enumerate(widths):
        owner += [(k, i, w) for i in range(w)]
        tone.append(rnd.uniform(-0.8, 0.8))
        cut.append(rnd.randrange(8, 56) if rnd.random() < 0.55 else -9)
        dark.append(rnd.random() < gaps)
    grain, broad, edge = noise(name + "g", 4), noise(name + "b", 16), noise("boardedge", 8)
    knots = [(rnd.randrange(64), rnd.randrange(64)) for _ in range(5)]

    def f(x, y):
        a, l = (y, x) if across else (x, y)
        k, i, w = owner[a % 64]
        if i == w - 1:
            return "wood", 0
        if abs(l - cut[k]) < 1:
            return "wood", 0
        s = base + tone[k] + (grain(a * 2, l // 5) - 0.5) * 1.7 * worn + (broad(x, y) - 0.5) * 1.1
        if l > cut[k] > 0:
            s -= 0.45
        if i == 0:
            s += 0.8
        for kx, ky in knots:
            d = math.hypot((a - kx) * 1.4, (l - ky) * 0.7)
            if d < 1.5:
                return "wood", 0.5
            if d < 3:
                s -= 0.7
        if cut[k] > 0 and i in (2, w - 4) and l - cut[k] in (3, -3):
            return "iron", 0
        if foot:
            s -= dirt(y, x, edge, 24)
        if soot:
            s -= 1.5 * (broad(x, 7) * 1.5 - y / 90 > 0.35) + 0.4
        return "wood", max(0.4, s)
    paint(name, 64, high, f)


def beam(name, base, ramp="wood"):
    """Four beams, one under the other, each 16 pixels wide, with the grain along x."""
    grain, broad = noise(name + "g", 4, 128), noise(name + "b", 16, 128)

    def f(x, y):
        k, i = y // 16, y % 16
        s = base + (grain(x // 6, y * 2) - 0.5) * 1.9 + (broad(x, y) - 0.5) * 1.1 + [0.3, -0.3, 0.1, -0.1][k]
        if i == 0:
            s += 1.0
        if i == 15:
            s -= 1.2
        if abs(i - 8 - math.sin(x * 0.12 + k) * 1.6) < 0.6 and broad(x + 9, y // 16 * 16) > 0.5:
            s = 0.4
        return ramp, s
    paint(name, 128, 64, f)


def shingles(name, ramp, base, variant, moss=False, gap="wood"):
    """Courses 16 pixels deep. Row 0 is up the slope."""
    rows = [(16, [13, 10, 12, 9, 11, 9]), (16, [10, 12, 9, 13, 11, 9]), (16, [12, 9, 11, 10, 9, 13]), (16, [9, 11, 13, 9, 12, 10])]
    own = cells(rows, name[:-1], variant)
    broad, small = noise(ramp + "sh", 16), noise(ramp + "si", 4)

    def f(x, y):
        a, b, wide, high, tone, nick = own[x, y]
        slip = int(nick[0]) + int(nick[1]) * int(nick[2])
        if b < 2:
            return ramp, 0
        if a == wide - 1:
            return ramp, 0
        if b >= high - slip:
            return ramp, 0
        s = base + tone * 0.75 + (broad(x, y) - 0.5) * 1.5 + (small(x // 2, y) - 0.5) * 0.8
        if b < 5:
            s -= 0.8
        if b in (high - slip - 1, high - slip - 2):
            s += 0.8
        if tone > 0.77 and nick[3]:
            return gap, 0.4 + small(x, y)
        if moss and broad(x + 30, y + 11) > 0.84 and small(x, y) > 0.25:
            return "moss", 1.2 + small(x, y) * 1.9
        return ramp, max(0.6, s)
    paint(name, 64, 64, f)


def tin(name, rust):
    big, small = noise(name + "r", 16), noise(name + "s", 4)

    def f(x, y):
        wave = [0.4, 1.2, 2.6, 2.2, 1.6, 1.2, 0.8, 0.3][x % 8]
        r = big(x, y) + (small(x, y // 2) - 0.5) * 0.35 + y / 64 * 0.12
        if y == 63 or y == 31 and x > 24:
            return "iron", 0
        if x % 16 == 2 and y % 32 in (4, 27):
            return "iron", 0
        if r > rust:
            return "copper", min(2.9, wave * 0.8 + (r - rust) * 2)
        return "iron", wave
    paint(name, 64, 64, f)


def area(p):
    return abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(p, p[1:] + p[:1]))) / 2


def split(p, o, d):
    """The two parts of a convex shape on either side of the line through o along d."""
    left, right = [], []
    for a, b in zip(p, p[1:] + p[:1]):
        sa, sb = ((q[0] - o[0]) * d[1] - (q[1] - o[1]) * d[0] for q in (a, b))
        (left if sa >= 0 else right).append(a)
        if sa * sb < 0:
            t = sa / (sa - sb)
            c = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
            left.append(c)
            right.append(c)
    return left, right


def full(p):
    return area(p) / sum(math.dist(a, b) for a, b in zip(p, p[1:] + p[:1])) ** 2


def cutting(w, h, count, seed):
    rnd = random.Random(seed)
    parts = [[(0, 0), (w, 0), (w, h), (0, h)]]
    while len(parts) < count:
        parts.sort(key=area)
        p = parts.pop()
        cx, cy = sum(q[0] for q in p) / len(p), sum(q[1] for q in p) / len(p)
        wide, high = max(q[0] for q in p) - min(q[0] for q in p), max(q[1] for q in p) - min(q[1] for q in p)
        best = None
        for _ in range(12):
            # Cut across the long side, off the square.
            a = (math.pi / 2 if wide > high else 0) + rnd.choice((-1, 1)) * rnd.uniform(0.25, 0.75)
            o = (cx + rnd.uniform(-0.16, 0.16) * wide, cy + rnd.uniform(-0.16, 0.16) * high)
            two = split(p, o, (math.cos(a), math.sin(a)))
            if min(map(len, two)) >= 3 and min(map(area, two)) > area(p) * 0.26:
                best = two
                break
        parts += best or list(split(p, (cx, cy), (0.3, 1)))
    return parts


def pane(name, w, h, count, seed, colours, frame=2, thick=1.0):
    """Leaded glass: the sheet is cut along straight lines at odd angles until it has count panes, uneven in size."""
    # Of many cuttings, keep the one whose thinnest pane is the fullest.
    tries = [(min(map(full, c)), i, c) for i in range(seed * 100, seed * 100 + 80) for c in [cutting(w, h, count, i)]]
    parts = max(tries)[2]
    rnd = random.Random(seed)
    edges = [(a, b) for p in parts for a, b in zip(p, p[1:] + p[:1])]
    order = list(range(count))
    rnd.shuffle(order)
    pick = [colours[i % len(colours)] for i in order]
    soot = noise(name, 16, 64, 64)

    def inside(p, x, y):
        side = [(b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0]) for a, b in zip(p, p[1:] + p[:1])]
        return min(side) >= 0 or max(side) <= 0

    def f(x, y):
        if min(x, w - 1 - x, y, h - 1 - y) < frame:
            return "wood", 0
        if any(lettering.near(x + 0.5, y + 0.5, a, b) < thick for a, b in edges):
            return "wood", 0
        i = next((i for i, p in enumerate(parts) if inside(p, x + 0.5, y + 0.5)), 0)
        ramp, step = pick[i]
        if soot(x, y) + (y / h - 0.5) * 0.3 > 0.8:
            step = max(0, step - 1)
        return ramp, step
    paint(name, w, h, f)


def in_frame(name, w, h, border, arched):
    """An unlit window in its wooden frame. An arched one is clear outside the arch."""
    n = noise(name, 8, 128, 128)
    cut = [((0, h * .45), (w, h * .3)), ((w * .45, h * .37), (w * .6, h)), ((0, h * .72), (w * .5, h * .62)), ((w * .55, 0), (w * .4, h * .39))]

    def depth(x, y):
        side = min(x, w - 1 - x, h - 1 - y)
        if not arched or y > w / 2:
            return side if arched else min(side, y)
        return min(side, w / 2 - math.hypot(x + .5 - w / 2, y + .5 - w / 2))

    def f(x, y):
        d = depth(x, y)
        if y >= h - border:
            return "wood", 3.2 + n(x * 2, y) - (y == h - 1) * 2
        if d < border:
            return "wood", 0 if d < 1 or d >= border - 1 else 2.2 + (n(x, y * 2) - .5) * 1.6 + (d < 2) * .8
        if any(lettering.near(x + .5, y + .5, p, q) < .9 for p, q in cut):
            return "wood", 0
        return "slate", .4 + n(x // 5 * 5, y // 7 * 7) * 1.8
    paint(name, w, h, f)
    ox, oy = REGIONS[name][:2]
    for y in range(h):
        for x in range(w):
            if depth(x, y) < 0:
                px[ox + x, oy + y] = (0, 0, 0, 0)


ROUGH = [(15, [27, 16, 21]), (12, [18, 25, 21]), (20, [31, 14, 19]), (17, [22, 24, 18])]
CUT = [(17, [35, 29]), (15, [23, 22, 19]), (18, [27, 37]), (14, [20, 26, 18])]
HUGE = [(34, [37, 27]), (30, [24, 40])]
CITY = [(20, [38, 26]), (14, [24, 22, 18]), (17, [30, 34]), (13, [19, 27, 18])]
BRICKS = [(8, [16] * 4)] * 8
for v in "abc":
    stones("hall_" + v, "hall", CUT, 3.3, v, rough=1.2)
    stones("wall_" + v, "city", CITY, 3.1, v)
for v in "ab":
    stones("stone_" + v, "stone", ROUGH, 2.9, v)
    stones("wall_big_" + v, "city", HUGE, 3.2, v, rough=1.0)
    stones("stone_foot_" + v, "stone", ROUGH, 2.7, v, True)
    stones("stone_shade_" + v, "stone", ROUGH, 1.5, v)
    stones("hall_foot_" + v, "hall", CUT, 3.1, v, True, rough=1.2)
    stones("brick_" + v, "brick", BRICKS, 2.7, v, rough=1.2)
    stones("brick_light_" + v, "brick", BRICKS, 3.7, v, rough=1.3)
stones("wall_foot", "footing", HUGE, 2.6, "a", True, rough=0.8, lush=0.45)
stones("trim", "hall", [(32, [64]), (32, [64])], 3.7, "a", rough=0.6, patch=0.7)
stones("trim_dark", "hall", [(64, [64])], 2.4, "a", rough=0.8)
stones("pier", "hall", [(32, [64]), (32, [64])], 3.6, "b", rough=0.6, patch=0.8)
stones("step", "city", [(64, [64])], 3.5, "a", rough=0.5, patch=0.8)
stones("trim_wall", "city", [(32, [64])], 3.7, "a", rough=0.9, high=32)
n_s, n_w = noise("riser", 4, 128, 16), noise("riserw", 16, 128, 16)
paint("coping", 128, 12, lambda x, y: ("city", 3.6 + (n_w(x, y) - 0.5) * 1.4 + (n_s(x, y) - 0.5) ))
paint("nose", 128, 6, lambda x, y: ("cloth", 2.2 + (n_w(x, y) - 0.5) * 1.6 + (n_s(x, y) - 0.5)))
paint("riser", 128, 16, lambda x, y: ("cloth", 2) if y < 2 else ("city", 2.4 + (n_w(x, y) - 0.5) * 1.3 + (n_s(x, y) - 0.5) - (y > 12) * 1.4))


# The older wall: two metres wide in three courses, the lowest in its own picture. Big blocks, joints a pixel wide, worn corners.
OLD_ROWS = [(0, 32, [77, 51]), (32, 32, [45, 83]), (64, 28, [70, 58])]
o_broad, o_small, o_edge = noise("oldn", 16, 128, 92), noise("olds", 4, 128, 92), noise("olde", 8, 128, 92)


def old(x, y):
    y0, high, widths = next(r for r in OLD_ROWS if r[0] <= y < r[0] + r[1])
    a, k = x, 0
    while a >= widths[k]:
        a -= widths[k]
        k += 1
    b, wide = y - y0, widths[k]
    l, r, t, d = a, wide - 1 - a, b, high - 1 - b
    damp = (91 - y) + (o_edge(x, 0) - 0.5) * 26
    off = 1.5 if damp < 16 else 0.8 if damp < 32 else 0
    if r < 1 or d < 1:
        return "old", 0
    if min(l, r) + min(t, d) < 1 + 4 * o_small(x // 9 * 9, y // 9 * 9):
        return "old", 0.5
    if damp < 13 and o_small(x, y) > 0.6:
        return "moss", 2 + (o_broad(x, y) > 0.5)
    s = 3.2 + (((k * 2 + y0 // 32) * 7) % 5 - 2) * 0.13 + (o_broad(x, y) - 0.5) * 1.1 + (o_small(x, y) - 0.5) * 0.4 - off
    if t < 1 or l < 1:
        s += 0.8
    elif d < 3:
        s -= 0.7
    return "old", s


paint("old_top", 128, 64, old)
paint("old_low", 128, 28, lambda x, y: old(x, y + 64))

W1, W2, W3 = [11, 9, 13, 10, 12, 9], [9, 12, 10, 14, 8, 11], [16, 13, 18, 17]
boards("boards_a", W1, 2.4)
boards("boards_b", W1, 2.2)
boards("boards_soot_a", W1, 2.4, soot=True)
boards("dark_boards_a", W3, 1.6, worn=0.8)
boards("dark_boards_b", W3, 1.8, worn=0.8)
beam("beam", 2.3)
beam("beam_dark", 1.5)


def plaster(name, up):
    big, small, stain = noise(name, 32), noise(name + "s", 4), noise(name + "t", 16)

    def f(x, y):
        e = min(x, 63 - x, y, 63 - y)
        hole = big(x, y) + (small(x, y) - 0.5) * 0.2 - (0.2 if e < 6 else 0)
        if name[-1] == "b" and hole > 0.62:
            return "wood", 0.3 if y % 7 == 6 else 1.8 + small(x // 3, y // 7 * 7)
        if name[-1] == "b" and hole > 0.585:
            return "plaster", 0
        crack = abs(math.sin(x * 0.13 + big(y, x) * 7) * 16 - (y - 30)) < 0.7 and stain(x, y) > 0.45
        return "plaster", 0 if crack else up + big(x + 20, y) * 1.4 + (stain(x, y) - 0.5) * 1.7 + (small(x, y) - 0.5) * 0.5
    paint(name, 64, 64, f)


for v in "ab":
    plaster("plaster_" + v, 1.0)
    plaster("plaster_light_" + v, 2.0)
for v in "abc":
    shingles("slate_" + v, "slate", 2.4, v, True)
tin("tin_a", 0.7)
tin("tin_b", 0.56)
in_frame("case_frame", 56, 72, 7, False)
in_frame("arch_frame", 46, 82, 5, True)
WARM = [("lamp", 2), ("lamp", 2), ("lamp", 1), ("lamp", 2), ("lamp", 1)]
pane("pane_lit", 40, 52, 5, 8, WARM, 1)
pane("pane_dim", 40, 52, 5, 9, [("copper", 3), ("copper", 2), ("copper", 3), ("copper", 1)], 1)
pane("lit_arch_a", 36, 72, 7, 3, WARM)
pane("lit_arch_b", 36, 72, 6, 11, WARM)
pane("dim_arch", 36, 72, 7, 3, [("copper", 3), ("copper", 2), ("copper", 3), ("copper", 1)])
pane("dark_arch", 36, 72, 6, 11, [("slate", 1), ("slate", 2), ("slate", 0), ("slate", 1)])
paint("lantern", 16, 24, lambda x, y: ("iron", 1) if y < 4 or y > 20 or x in (0, 1, 14, 15) or y == 12 else ("lamp", 2 if 4 < x < 11 and 7 < y < 18 else 1))

boards("door", [13, 12, 14, 12, 13], 2.7, high=96)
grain = noise("strap", 4)
ox, oy = REGIONS["door"][:2]
for y in range(96):
    for x in range(64):
        for top in (14, 48, 78):
            if top <= y < top + 6:
                step = 0 if y == top + 5 else 2 if y == top or x % 10 in (4, 5) and y - top in (2, 3) else 1
                px[ox + x, oy + y] = RAMPS["iron"][step] + (255,)

n_i, n_c = noise("iron", 4, 128, 32), noise("copper", 8, 128, 32)
paint("iron", 128, 32, lambda x, y: ("iron", 0.7 + n_c(x, y) * 1.9) if n_i(x, y) < 0.86 else ("copper", 0.8 + n_i(x, y)))
paint("copper", 128, 32, lambda x, y: ("copper", 0.8 + n_c(x, y) * 2.6) if n_i(x + 9, y) < 0.88 else ("stone", 2.6))
paint("dark", 16, 16, lambda x, y: ("wood", 0))
paint("rag", 32, 32, lambda x, y: ("cloth", 1.6 + math.sin(x / 2.6 + n_i(x, y)) * 1.0 + n_c(x, y) - (y > 27)))
def sacking(x, y):
    """Undyed cloth: a coarse weave, a stain and two loose folds."""
    fold = min(abs(x + math.sin(y * 0.2) * 3 - 7), abs(x - math.sin(y * 0.15) * 4 - 24))
    return "plaster", 2.5 + (n_c(x, y) - 0.5) * 1.0 + ((x + y) % 2) * 0.3 - (0.9 if fold < 0.8 else 0) - y / 40


paint("sack", 32, 32, sacking)
paint("coal", 32, 32, lambda x, y: ("iron", n_i(x * 2, y * 2) * 2.4))

# Drips of soot and damp, drawn on their side: x runs down the wall. Every drip has its own length.
for n in (1, 2, 3):
    rnd = random.Random(n * 100)
    grain = noise(f"soot{n}", 4, 96, 18)
    drips = []
    while len(drips) < 18:
        y = len(drips)
        long = (1 - abs(y - 8) / 10) * rnd.choice([18, 34, 50, 70, 100])
        drips += [long] * rnd.choice([1, 1, 2, 3])
    paint(f"soot_{n}", 96, 18, lambda x, y: ("stone", 1 if grain(x, y) < 0.7 else 0))
    ox, oy = REGIONS[f"soot_{n}"][:2]
    for y in range(18):
        for x in range(96):
            if x > drips[y] or grain(x, y) < 0.18 + 0.45 * x / 96:
                px[ox + x, oy + y] = (0, 0, 0, 0)

# Trodden earth with small stones in it, for the foot of a broken wall.
n_e, n_p = noise("earth", 12, 48, 48), noise("pebble", 4, 48, 48)
paint("earth", 48, 48, lambda x, y: ("footing", 0.7 + n_e(x, y) * 2.0 + (1.2 if n_p(x, y) > 0.8 else 0)))
# Stonework so far down that only a few edges show.
n_d, n_f = noise("deep", 16, 64, 48), noise("deep2", 4, 64, 48)
paint("deep", 64, 48, lambda x, y: ("stone", 0.55 + n_d(x, y) * 0.75 + (0.35 if n_f(x, y) > 0.7 else 0)))
# One dressed stone of the old work: a worn drafted edge round a flat face.
n_k, n_j = noise("king", 16, 96, 28), noise("king2", 4, 96, 28)
paint("king", 96, 28, lambda x, y: ("old", 3.1 + (n_k(x, y) - 0.5) * 1.9 + (n_j(x, y) - 0.5) * 0.9))
# A skin, uneven at its edges, with the darker line of the back down its middle.
n_h, n_g = noise("hide", 16, 32, 64), noise("hide2", 4, 32, 64)
paint("hide", 32, 64, lambda x, y: ("copper", min(2.0, 1.0 + (n_h(x, y) - 0.5) * 2.0 + (n_g(x, y) - 0.5) * 0.8 - (0.9 if abs(x - 16 - (n_h(3, y) - 0.5) * 5) < 1.6 else 0))))
ox, oy = REGIONS["hide"][:2]
for y in range(64):
    # Broad at the fore legs and the hind legs, and drawn in between them.
    half = 11 + 3.5 * math.cos((y - 12) * math.pi / 20) + (n_g(9, y) - 0.5) * 3 - max(0, y - 57) * 1.6
    for x in range(32):
        if abs(x - 15.5) > half:
            px[ox + x, oy + y] = (0, 0, 0, 0)
# A raw skin laid over a beam, pale, with its legs hanging off both ends.
n_r, n_q = noise("skin", 8, 54, 18), noise("skin2", 2, 54, 18)
paint("skin", 54, 18, lambda x, y: ("plaster", 2.3 + (n_r(x, y) - 0.5) * 1.6 + (n_q(x, y) - 0.5) * 0.6))
ox, oy = REGIONS["skin"][:2]
for y in range(18):
    end = 1 + abs(((y * 2) % 18) - 9) * 0.55 + n_q(3, y) * 2
    for x in range(54):
        if min(x, 53 - x) < end:
            px[ox + x, oy + y] = (0, 0, 0, 0)
# The light of a furnace on the wall behind it, white at the fire and dying out above.
n_u, n_w = noise("furnace", 16, 32, 64), noise("furnace2", 4, 32, 64)
def furnace(x, y):
    up, out = 63 - y, abs(x - 15.5)
    # The mouth is a round-headed opening, with a dark iron frame, 5 pixels off the floor.
    head = 6 - (36 - min(out, 6) ** 2) ** 0.5
    if out < 6 and 5 <= up < 27 - head:
        return ("lamp", 2.7 - (up - 5) * 0.075 - out * 0.08 + (n_w(x, y) - 0.5) * 0.7)
    if out < 8.5 and 3 <= up < 30 - head:
        return ("iron", 1.2)
    s = 2.6 - max(0, up - 26) * 0.075 - max(0, out - 9) * 0.12 + (n_u(x, y) - 0.5) * 0.9
    if y % 5 == 0 or (x + (y // 5 % 2) * 4) % 8 == 0:
        s -= 0.9
    return ("copper", s) if s > 0 else ("wood", 0)


paint("furnace", 32, 64, furnace)
# Its light on the floor, strongest at the mouth.
paint("furnace_floor", 16, 48, lambda x, y: ("copper", max(0, 3.6 - y * 0.07 - abs(x - 7.5) * 0.12)) if y < 44 else ("wood", 0))
# One rough stone with no joint in it.
n_r, n_q = noise("rock", 8, 64, 24), noise("rock2", 4, 64, 24)
paint("rock", 64, 24, lambda x, y: ("hall", 3.35 + (n_r(x, y) - 0.5) * 1.5 + (n_q(x, y) - 0.5) * 1.1))
# A cushion of moss with a ragged edge.
paint("moss", 48, 48, lambda x, y: ("moss", 1.2 + n_p(x, y) * 1.5 + n_e(x, y) * 0.9))
ox, oy = REGIONS["moss"][:2]
for y in range(48):
    for x in range(48):
        if math.hypot(x - 23.5, y - 23.5) > 9 + n_e(x + 5, y) * 14 + n_p(x, y) * 7:
            px[ox + x, oy + y] = (0, 0, 0, 0)

img.save(HERE / "atlas.png")
# Two neighbours as one picture two metres wide.
PAIRS = ("stone", "stone_foot", "stone_shade", "hall", "hall_foot", "brick", "brick_light", "wall", "boards", "dark_boards", "plaster", "plaster_light", "slate", "tin")
for n in PAIRS:
    REGIONS[n + "_ab"] = [*REGIONS[n + "_a"][:2], 128, 64]
for n in ("hall", "wall", "slate"):
    REGIONS[n + "_bc"] = [*REGIONS[n + "_b"][:2], 128, 64]
# Names that the timber parts use.
REGIONS["boards_soot_b"] = REGIONS["boards_soot_a"]
for n in (4, 5):
    REGIONS[f"soot_{n}"] = REGIONS[f"soot_{n - 3}"]
REGIONS["brick"] = REGIONS["brick_a"]
REGIONS["boards_bc"] = REGIONS["boards_ab"]
REGIONS["stone_c"] = REGIONS["stone_b"]
REGIONS["stone_bc"] = REGIONS["stone_ab"]
(HERE / "regions.json").write_text(json.dumps(REGIONS), encoding="utf-8")
bg = Image.new("RGB", (SIZE * 2, SIZE * 2), (70, 0, 70))
big = img.resize((SIZE * 2, SIZE * 2), 0)
bg.paste(big, (0, 0), big)
bg.save(HERE / "atlas_view.png")
allowed = {c for r in RAMPS.values() for c in r}
wrong = {c[1][:3] for c in img.getcolors(99999) if c[1][3]} - allowed
print(len(REGIONS), "regions, off the palette:", wrong or "none")
