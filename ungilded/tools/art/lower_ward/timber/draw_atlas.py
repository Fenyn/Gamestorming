"""Paint the atlas of the lower ward's timber buildings, 64 pixels to a metre.

    python tools/art/lower_ward/timber/draw_atlas.py

Every colour is in RAMPS, the table in design/world/lower_ward/REFERENCES.md. The tavern window's colours are GLASS.
Dirt is painted here, because the see-through shader does not read vertex colours.
Writes atlas.png, atlas_view.png and regions.json for build_timber.gd.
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
    "stone": "12171a 1a2124 242c2f 30393b 3e4847",
    "slate": "181b24 20242f 2a2f3b 353b48 424956",
    "wood": "1c1613 2b211b 3d3026 504032 645240",
    "brick": "241917 35231f 482f29 5b3c33 6e4a3d",
    "plaster": "3f372f 51473c 63584a 756959",
    "iron": "1a1c21 282b31 3a3e45",
    "copper": "30211a 453024 5c4231 704c25 916e46",
    "cloth": "353034 4a4447 625a59 7c7370",
    "lamp": "e0641a ffa53a ffe08a",
    "GLASS": "e8887c f68a4c f19a77 f3ab73 fdad52 ecba5a",
    "moss": "090b04 141b0b 1f2815 2c3a20",
    # The king's stone, the same as the older wall in house D (tools/art/lower_ward/stone/draw_atlas.py). Not on the table.
    "old": "1d1c1b 2a2826 383634 45423e 514d48",
}
RAMPS = {k: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in v.split()] for k, v in RAMPS.items()}
REGIONS = {}
img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
px = img.load()
# Where each picture lies in the atlas.
PLACE = {'stone_a': (0, 0),
         'stone_b': (64, 0),
         'stone_c': (128, 0),
         'stone_foot_a': (192, 0),
         'stone_foot_b': (256, 0),
         'stone_shade_a': (320, 0),
         'stone_shade_b': (384, 0),
         'stone_pier': (448, 0),
         'boards_a': (0, 64),
         'boards_b': (64, 64),
         'boards_c': (128, 64),
         'boards_foot_a': (192, 64),
         'boards_foot_b': (256, 64),
         'boards_soot_a': (320, 64),
         'boards_soot_b': (384, 64),
         'brick': (448, 64),
         'clap_a': (0, 128),
         'clap_b': (64, 128),
         'king': (128, 128),
         'clap_foot_a': (192, 128),
         'dark_boards_a': (256, 128),
         'dark_boards_b': (320, 128),
         'beam_blue': (384, 128),
         'beam': (0, 192),
         'beam_dark': (128, 192),
         'plaster_a': (256, 192),
         'plaster_b': (320, 192),
         'iron': (384, 192),
         'copper': (384, 224),
         'slate_a': (0, 256),
         'slate_b': (64, 256),
         'slate_c': (128, 256),
         'shingle_a': (192, 256),
         'shingle_b': (256, 256),
         'clay_a': (448, 352),
         'tin_a': (320, 256),
         'tin_b': (384, 256),
         'rag': (448, 256),
         'sack': (480, 256),
         'edge': (448, 288),
         'door_glass': (480, 288),
         'tavern_glass': (0, 320),
         'arch_frame': (192, 320),
         'lit_arch_a': (240, 320),
         'lit_arch_b': (276, 320),
         'case_frame': (312, 320),
         'pane_lit': (368, 320),
         'pane_dim': (408, 320),
         'coal': (448, 320),
         'lantern': (480, 320),
         'dark': (368, 376),
         'lamp': (384, 376),
         'rim': (400, 376),
         'sign': (0, 428),
         'letters': (192, 428),
         'mug': (384, 428),
         'king_foot': (368, 392),
         'linen': (444, 428),
         'kettle': (242, 395),
         'king_trim': (480, 484),
         'soot_1': (0, 484),
         'soot_2': (96, 484),
         'soot_3': (192, 484),
         'soot_4': (288, 484),
         'soot_5': (384, 484)}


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


def stones(name, ramp, rows, base, variant="", foot=False, rough=0.9, round_=False):
    own = cells(rows, ramp + str(rows), variant)
    broad, small, edge = noise(ramp + "n", 16), noise(ramp + "s", 4), noise(ramp + "e", 8)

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
        s = base + tone + (broad(x, y) - 0.5) * 1.3 + (small(x, y) - 0.5) * rough
        if b == 0 or (b == 1 and a < wide * 0.6):
            s += 0.9
        elif b == high - 2:
            s -= 0.8
        if foot and y > 34 and broad(x + 13, y) > 0.62 and small(x, y + 5) > 0.35:
            return "moss", 1.6 + small(x, y) * 1.8
        return ramp, max(0.6, s - off)
    paint(name, 64, 64, f)


ROUGH = [(15, [27, 16, 21]), (12, [18, 25, 21]), (20, [31, 14, 19]), (17, [22, 24, 18])]
for v in "abc":
    stones("stone_" + v, "stone", ROUGH, 2.9, v)
for v in "ab":
    stones("stone_foot_" + v, "stone", ROUGH, 2.7, v, True)
COBBLE = [(11, [14, 11, 16, 10, 13]), (12, [12, 15, 10, 14, 13]), (10, [16, 11, 13, 12, 12]), (11, [11, 14, 13, 15, 11]), (10, [13, 12, 15, 10, 14]), (10, [12, 16, 11, 13, 12])]
for v in "ab":
    stones("stone_shade_" + v, "stone", ROUGH, 1.5, v)
stones("stone_pier", "stone", [(64, [64])], 3.6, "a", rough=1.4)
BRICKS = [(8, [16] * 4)] * 8
stones("brick", "brick", BRICKS, 2.7, "a", rough=1.2)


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
            s -= 0.7 * (broad(x, 7) * 1.5 - y / 90 > 0.35) + 0.45
        return "wood", max(0.4, s)
    paint(name, 64, high, f)


W1, W2, W3 = [11, 9, 13, 10, 12, 9], [9, 12, 10, 14, 8, 11], [16, 13, 18, 17]
boards("boards_a", W1, 2.4)
boards("boards_b", W1, 2.2)
boards("boards_c", W1, 2.6)
boards("boards_foot_a", W1, 2.4, foot=True)
boards("boards_foot_b", W1, 2.3, foot=True)
for v in "ab":
    boards("boards_soot_" + v, W1, 2.4, soot=True)
boards("clap_a", W2, 2.7, across=True)
boards("clap_b", W2, 2.4, across=True)
boards("clap_foot_a", W2, 2.6, across=True, foot=True)
boards("dark_boards_a", W3, 1.6, worn=0.8)
boards("dark_boards_b", W3, 1.8, worn=0.8)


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


beam("beam", 2.3)
beam("beam_dark", 1.5)
beam("beam_blue", 1.4, "slate")

for v in "ab":
    big, small, stain, edge = noise("pl" + v, 32), noise("pls" + v, 4), noise("plt" + v, 16), noise("ple", 8)

    def plaster(x, y, v=v, big=big, small=small, stain=stain):
        e = min(x, 63 - x, y, 63 - y)
        hole = big(x, y) + (small(x, y) - 0.5) * 0.2 - (0.2 if e < 6 else 0)
        if v == "b" and hole > 0.62:
            return "wood", 0.3 if y % 7 == 6 else 1.8 + small(x // 3, y // 7 * 7)
        if v == "b" and hole > 0.585:
            return "plaster", 0
        crack = abs(math.sin(x * 0.13 + big(y, x) * 7) * 16 - (y - 30)) < 0.7 and stain(x, y) > 0.45
        return "plaster", 0 if crack else 1.0 + big(x + 20, y) * 1.4 + (stain(x, y) - 0.5) * 1.7 + (small(x, y) - 0.5) * 0.5
    paint("plaster_" + v, 64, 64, plaster)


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


for v in "abc":
    shingles("slate_" + v, "slate", 2.4, v, True)
for v in "ab":
    shingles("shingle_" + v, "wood", 2.5, v, True, "wood")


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


tin("tin_a", 0.7)
tin("tin_b", 0.56)

# ---- openings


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


def lead(w, h, edges, thick=2):
    """The pixels of leading along the edges. A line steps by one pixel after equal runs, so that no edge looks sawn."""
    out = set()
    for a, b in edges:
        flat = abs(b[0] - a[0]) >= abs(b[1] - a[1])
        (u0, v0), (u1, v1) = sorted((p if flat else (p[1], p[0])) for p in (a, b))
        rise = round(v1) - round(v0)
        run = max(1, round((u1 - u0) / max(1, abs(rise) + 1)))
        for u in range(round(u0), round(u1) + 1):
            v = round(v0) + min(abs(rise), (u - round(u0)) // run) * (1 if rise > 0 else -1)
            for t in range(thick):
                q = (u, v + t - thick // 2) if flat else (v + t - thick // 2, u)
                if 0 <= q[0] < w and 0 <= q[1] < h:
                    out.add(q)
    return out


def rooms(w, h, walls, owner):
    """Gives every space between the leads one owner, the one most of its pixels have."""
    of = {}
    for start in ((x, y) for y in range(h) for x in range(w)):
        if start in of or start in walls:
            continue
        group, todo = [], [start]
        of[start] = None
        while todo:
            x, y = todo.pop()
            group.append((x, y))
            for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= q[0] < w and 0 <= q[1] < h and q not in walls and q not in of:
                    of[q] = None
                    todo.append(q)
        votes = [owner(*q) for q in group]
        best = max(set(votes), key=votes.count)
        for q in group:
            of[q] = best
    return of


def pane(name, w, h, count, seed, colours, frame=2):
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

    # A side that lies along a longer one of the neighbour's is the same lead.
    long = lambda e: math.dist(*e)
    once = [e for i, e in enumerate(edges) if not any(max(lettering.near(*e[0], *o), lettering.near(*e[1], *o)) < 1 and (long(o), j) > (long(e), i) for j, o in enumerate(edges) if j != i)]
    walls = lead(w, h, once)
    of = rooms(w, h, walls, lambda x, y: next((i for i, p in enumerate(parts) if inside(p, x + 0.5, y + 0.5)), 0))

    def f(x, y):
        if min(x, w - 1 - x, y, h - 1 - y) < frame or (x, y) in walls:
            return "wood", 0
        ramp, step = pick[of[x, y]]
        if soot(x, y) + (y / h - 0.5) * 0.3 > 0.8:
            step = max(0, step - 1)
        return ramp, step
    paint(name, w, h, f)


WARM = [("lamp", 2), ("lamp", 2), ("lamp", 1), ("lamp", 2), ("lamp", 1)]
pane("pane_lit", 40, 52, 5, 8, WARM, 1)
pane("pane_dim", 40, 52, 5, 9, [("copper", 3), ("copper", 2), ("copper", 3), ("copper", 1)], 1)


def in_frame(name, w, h, border, arched):
    """An unlit window in its wooden frame. An arched one is clear outside the arch."""
    n = noise(name, 8, 128, 128)
    cut = [((0, h * .45), (w, h * .3)), ((w * .45, h * .37), (w * .6, h)), ((0, h * .72), (w * .5, h * .62)), ((w * .55, 0), (w * .4, h * .39))]

    walls = lead(w, h, cut)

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
        if (x, y) in walls:
            return "wood", 0
        return "slate", .4 + n(x // 5 * 5, y // 7 * 7) * 1.8
    paint(name, w, h, f)
    ox, oy = REGIONS[name][:2]
    for y in range(h):
        for x in range(w):
            if depth(x, y) < 0:
                px[ox + x, oy + y] = (0, 0, 0, 0)


in_frame("case_frame", 56, 72, 7, False)
in_frame("arch_frame", 46, 82, 5, True)
# One side of a caged lantern.
paint("lantern", 16, 24, lambda x, y: ("iron", 1) if y < 4 or y > 20 or x in (0, 1, 14, 15) or y == 12 else ("lamp", 2 if 4 < x < 11 and 7 < y < 18 else 1))
pane("lit_arch_a", 36, 72, 7, 3, WARM)
pane("lit_arch_b", 36, 72, 6, 11, WARM)
# The street window has the same twelve panes as the window inside the tavern room (tools/art/story_sets/draw_atlas.py),
# seen from the other side, so mirrored, and lit. Corners are on an 84 x 54 grid.
ROOM = [("p", (0, 0), (19, 0), (24, 21), (0, 17)), ("a", (19, 0), (41, 0), (37, 16), (24, 21)), ("y", (41, 0), (62, 0), (58, 23), (37, 16)),
        ("r", (62, 0), (84, 0), (84, 15), (58, 23)), ("y", (0, 17), (24, 21), (16, 37), (0, 34)), ("r", (24, 21), (37, 16), (44, 36), (31, 42), (16, 37)),
        ("p", (37, 16), (58, 23), (62, 38), (44, 36)), ("a", (58, 23), (84, 15), (84, 35), (62, 38)), ("a", (0, 34), (16, 37), (20, 54), (0, 54)),
        ("p", (16, 37), (31, 42), (36, 54), (20, 54)), ("y", (31, 42), (44, 36), (62, 38), (57, 54), (36, 54)), ("p", (62, 38), (84, 35), (84, 54), (57, 54))]
LIT = {"a": (("GLASS", 4), ("GLASS", 1)), "p": (("GLASS", 2), ("GLASS", 3)), "r": (("GLASS", 0), ("GLASS", 0)), "y": (("lamp", 2), ("GLASS", 5))}


def street_glass(w, h):
    soot = noise("street_glass", 16, 64, 64)
    panes = [(c, [((84 - x) * w / 84, y * h / 54) for x, y in ps]) for c, *ps in ROOM]

    walls = lead(w, h, {tuple(sorted(e)) for _, ps in panes for e in zip(ps, ps[1:] + ps[:1])}, 3)

    def owner(x, y):
        for c, ps in panes:
            side = [(b[0] - a[0]) * (y + .5 - a[1]) - (b[1] - a[1]) * (x + .5 - a[0]) for a, b in zip(ps, ps[1:] + ps[:1])]
            if min(side) >= 0 or max(side) <= 0:
                return c
        return "p"
    of = rooms(w, h, walls, owner)

    def f(x, y):
        if (x, y) in walls:
            return "wood", 0
        return LIT[of[x, y]][1 if soot(x, y) + (y / h - .5) * .5 > .6 else 0]
    paint("tavern_glass", w, h, f)


street_glass(192, 108)
pane("door_glass", 32, 32, 4, 5, [("GLASS", 0), ("GLASS", 5), ("GLASS", 1), ("GLASS", 3)], 0)

n_i, n_c, n_r = noise("iron", 4, 128, 32), noise("copper", 8, 128, 32), noise("rust", 16, 128, 32)
paint("iron", 128, 32, lambda x, y: ("iron", 0.7 + n_c(x, y) * 1.9) if n_i(x, y) < 0.86 else ("copper", 0.8 + n_i(x, y)))
paint("copper", 128, 32, lambda x, y: ("copper", 0.8 + n_c(x, y) * 2.6) if n_i(x + 9, y) < 0.88 else ("stone", 2.6))
paint("dark", 16, 16, lambda x, y: ("wood", 0))
paint("lamp", 16, 16, lambda x, y: ("lamp", 1 if min(x, 15 - x) < 3 else 2))
paint("rag", 32, 32, lambda x, y: ("cloth", 1.6 + math.sin(x / 2.6 + n_i(x, y)) * 1.0 + n_c(x, y) - (y > 27)))
paint("sack", 32, 32, lambda x, y: ("copper", 1.2 + math.sin(x / 3.1) * 0.7 + n_c(x, y) * 1.4 - (y > 27)))
paint("edge", 32, 32, lambda x, y: ("copper", 1) if y % 11 == 10 else ("copper", 2.75 + (n_i(x // 5 * 2, y * 3) - .5) * 1.7 + (.5 if y % 11 == 0 else 0)))
paint("rim", 32, 16, lambda x, y: ("iron", 2 if y < 5 else 1 if y < 11 else 0))
paint("coal", 32, 32, lambda x, y: ("iron", n_i(x * 2, y * 2) * 2.4))

n_b = noise("board", 8, 192, 64)
n_bg = noise("boardgrain", 4, 192, 64)


def sign_wood(x, y):
    s = 1.0 + (n_bg(x // 7, y) - 0.5) * 1.3 + (n_b(x, y) - 0.5) * 0.9
    if y in (17, 36):
        return "copper", 0
    if y in (18, 37):
        s += 0.7
    return "copper", max(0.4, min(1.9, s))


paint("sign", 192, 56, sign_wood)
letters = lettering.place(192, 56)


def sign_text(x, y):
    if (x, y) in letters:
        return ("plaster", 3) if n_bg(x, y) < 0.9 else ("copper", 4)
    if (x - 1, y - 1) in letters:
        return "copper", 0
    return sign_wood(x, y)


paint("letters", 192, 56, sign_text)
ox, oy = REGIONS["letters"][:2]
for y in range(56):
    for x in range(192):
        if (x, y) not in letters and (x - 1, y - 1) not in letters:
            px[ox + x, oy + y] = (0, 0, 0, 0)
MUG = """
..####........
.######.......
########......
########......
#......#####..
#.####.#...##.
#.####.#....#.
#.####.#....#.
#.####.#...##.
#.####.#####..
#.####.#......
########......
""".split()


def mug(x, y):
    a, b = ((x - 1) // 2, (y - 5) // 2) if x < 30 else ((58 - x) // 2, (y - 5) // 2)
    if 0 <= b < len(MUG) and 0 <= a < len(MUG[b]) and MUG[b][a] == "#":
        return "copper", 4 if (x + y) % 9 else 3
    return "copper", 1.0 + n_c(x, y) * 1.2 + (0.8 if y < 2 else 0)


paint("mug", 60, 34, mug)

# Soot that has run down from a source, drawn on its side: x runs down the wall. A wide stain, then a few runs that thin out.
# Two even steps darker than the wall it lies on: 1 to 3 for plaster, 4 for wood, 5 for stone.
for n in range(1, 6):
    ramp, core = [("plaster", 0), ("wood", 1), ("stone", 0)][max(0, n - 3)]
    ox, oy = PLACE[f"soot_{n}"]
    paint(f"soot_{n}", 96, 18, lambda x, y: (ramp, 0))
    rnd = random.Random(n * 7)
    runs = [(8.5, 9.0, rnd.randint(30, 42))] + [(c + rnd.uniform(-1, 1), rnd.uniform(2.6, 4.2), rnd.randint(52, 94)) for c in (3.5, 8.5, 13.5)]
    for y in range(18):
        for x in range(96):
            down = x // 6 * 6
            deep = max(1 - abs(y - c) / max(0.01, half * (1 - down / long) ** .6) if down < long else -1 for c, half, long in runs)
            if deep <= 0:
                px[ox + x, oy + y] = (0, 0, 0, 0)
            else:
                px[ox + x, oy + y] = RAMPS[ramp][core if deep > .55 and x < 40 else core + 1] + (255,)

shingles("clay_a", "brick", 2.0, "a", True, "wood")

# The chapel in house M: two courses of big cut blocks, joints a pixel wide, worn corners.
k_broad, k_small = noise("kingn", 16), noise("kings", 4)


def king(x, y):
    row = y // 32
    a, k = (x + row * 21) % 64, 0
    widths = [(37, 27), (24, 40)][row]
    if a >= widths[0]:
        a, k = a - widths[0], 1
    b, wide = y % 32, widths[k]
    l, r, t, d = a, wide - 1 - a, b, 31 - b
    if r < 1 or d < 1:
        return "old", 0
    if min(l, r) + min(t, d) < 1 + 3 * k_small(x // 9 * 9, y // 9 * 9):
        return "old", 0.5
    s = 3.2 + [0.2, -0.25, -0.1, 0.25][row * 2 + k] + (k_broad(x, y) - 0.5) * 1.1 + (k_small(x, y) - 0.5) * 0.4
    if t < 1 or l < 1:
        s += 0.8
    elif d < 3:
        s -= 0.7
    return "old", s


paint("king", 64, 64, king)
paint("king_trim", 32, 18, lambda x, y: ("old", 3.7 + (k_broad(x, y) - 0.5) * 1.2 + (k_small(x, y) - 0.5) * 0.5 - (y > 16) * 1.2 + (y < 1) * 0.6))
# Damp and moss along the foot of that wall. Clear above a ragged line.
paint("king_foot", 80, 36, lambda x, y: ("moss", 1.6 + n_i(x, y)) if y > 20 and n_i(x + 7, y) > 0.7 else ("old", 1 if y < 24 else 0.6))
ox, oy = PLACE["king_foot"]
for y in range(36):
    for x in range(80):
        if 35 - y > 8 + n_c(x, 3) * 22 + (n_i(x, y) - 0.5) * 6:
            px[ox + x, oy + y] = (0, 0, 0, 0)
# Washed sheets: folds that run down, a hem and a few stains that will not come out.
paint("linen", 64, 56, lambda x, y: ("plaster" if n_c(x, y) < 0.62 or y > 50 else "cloth", 3.0 + math.sin(x / 4.2 + n_c(x, y) * 2.4) * 0.75 + (n_i(x // 2 * 2, y) - 0.5) * 0.7 - (y > 53) * 1.1 - y / 90))
# Beaten copper, rim at the top. A bright line under the rim, soot low down.
def kettle(x, y):
    q = n_i(x, y)
    if y < 2: return "copper", 4
    if y == 2: return "copper", 1
    if y in (4, 5, 6) and q > 0.5: return "GLASS", 1
    if y > 15 + n_c(x, y) * 4: return "copper", 1
    if y > 12 or q < 0.18: return "copper", 3
    return ("copper", 4) if q > 0.66 else ("brick", 4)


paint("kettle", 64, 20, kettle)
img.save(HERE / "atlas.png")
# Two neighbours as one picture two metres wide.
for n in ("stone", "stone_foot", "stone_shade", "boards", "boards_foot", "boards_soot", "clap", "dark_boards", "plaster", "slate", "shingle", "tin"):
    x, y = REGIONS[n + "_a"][:2]
    REGIONS[n + "_ab"] = [x, y, 128, 64]
for n in ("stone", "boards", "slate"):
    x, y = REGIONS[n + "_b"][:2]
    REGIONS[n + "_bc"] = [x, y, 128, 64]
(HERE / "regions.json").write_text(json.dumps(REGIONS), encoding="utf-8")
bg = Image.new("RGB", (SIZE * 2, SIZE * 2), (70, 0, 70))
big = img.resize((SIZE * 2, SIZE * 2), 0)
bg.paste(big, (0, 0), big)
bg.save(HERE / "atlas_view.png")
allowed = {c for r in RAMPS.values() for c in r}
wrong = {c[1][:3] for c in img.getcolors(99999) if c[1][3]} - allowed
print(len(REGIONS), "regions, off the palette:", wrong or "none")
