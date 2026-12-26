"""Paint the atlas of the lower ward's rooms (loft, forge, neighbour's home), 64 pixels to a metre.

    python tools/art/lower_ward/rooms/draw_atlas.py

Every colour comes from the ramps below, which are the table in design/world/lower_ward/REFERENCES.md.
"day" is the concept painting's pale light, for window panes only. REGIONS goes to regions.json for build_rooms.gd.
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
    "stone": "181b24 20242f 2a2f3b 353b48 424956",
    "wood": "1c1613 2b211b 3d3026 504032 645240",
    "brick": "241917 35231f 482f29 5b3c33 6e4a3d",
    "plaster": "3f372f 51473c 63584a 756959",
    "iron": "1a1c21 282b31 3a3e45",
    "worn": "30211a 453024 5c4231 704c25 916e46",
    "grey": "353034 4a4447 625a59 7c7370",
    "fire": "e0641a ffa53a ffe08a",
    "day": "7c7370 ccbca7",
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
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        a, b = g[j % ny][i % nx], g[j % ny][(i + 1) % nx]
        c, d = g[(j + 1) % ny][i % nx], g[(j + 1) % ny][(i + 1) % nx]
        return (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v
    return at


def blot(x, y, cx, cy, r, n):
    """How deep x, y lies in an uneven round stain, 0 outside it."""
    return max(0.0, 1 - math.hypot(x - cx, y - cy) / (r * (0.7 + 0.6 * n(x, y))))


def blocks(name, ramp, rows, base, rough, joint=0, soot=0.0, cloud=1.4):
    random.seed(name)
    n1, n2 = noise(name, 16), noise(name + "b", 4)
    owner, y0 = {}, 0
    for r, (hh, widths) in enumerate(rows):
        x0 = (r * 21) % 64 if len(set(widths)) > 1 else (r % 2) * widths[0] // 2
        for ww in widths:
            tone = random.uniform(-0.6, 0.6)
            for y in range(hh):
                for x in range(ww):
                    X = (x0 + x) % 64
                    if x == ww - 1 or y == hh - 1:
                        s = joint
                    else:
                        s = base + tone + (n1(X, y0 + y) - 0.5) * cloud + (n2(X, y0 + y) - 0.5) * rough
                        s += 0.8 if y == 0 else -0.6 if y == hh - 2 else 0
                    owner[X, y0 + y] = s - soot * n1(X, y0 + y)
            x0 += ww
        y0 += hh
    paint(name, 64, 64, lambda x, y: (ramp, owner[x, y]))


def planks(name, wide, base, worn, along_x=True, nails=True, seed=None, stain=None, gap=0):
    """Boards with their grain, ends and nails. The same seed gives the same boards, so a stained metre joins the clean ones."""
    seed = seed or name
    random.seed(seed)
    n, streak = noise(seed, 8), noise(seed + "s", 4)
    tones = [random.uniform(-0.8, 0.8) for _ in range(64 // wide)]
    cuts = [random.randrange(64) for _ in tones]

    def f(a, b):
        x, y = (a, b) if along_x else (b, a)
        k, e = y // wide, y % wide
        if e == wide - 1:
            return "wood", gap
        if x == cuts[k]:
            return "wood", 0.5
        if nails and e == wide // 2 and (x - cuts[k]) % 64 in (3, 61):
            return "iron", 1
        # Grain runs long and thin; the broad wear is faint, or the boards look spotted.
        s = base + tones[k] + (streak(x // 5, y * 2) - 0.5) * worn * 0.75 + (n(x // 2, y) - 0.5) * 0.7 + (0.6 if e == 0 else 0)
        if stain:
            d = stain(a, b)
            s = min(s, 4) - d
            if d > 0.9:
                return "damp", max(0, s + 0.6)
        return "wood", s
    paint(name, 64, 64, f)


n_b = noise("blot", 8)
planks("floor_a", 16, 2.4, 1.9, seed="floor")
planks("floor_b", 8, 2.3, 1.9)
planks("floor_wet", 16, 2.4, 1.9, seed="floor", stain=lambda x, y: min(1.6, blot(x, y, 32, 32, 30, n_b) * 4))
planks("boards", 16, 1.9, 1.7, along_x=False)
planks("roof_a", 16, 1.7, 1.5, seed="roof")
planks("roof_b", 16, 1.9, 1.8)
planks("roof_wet", 16, 1.7, 1.5, seed="roof", stain=lambda x, y: min(1.6, blot(x, y, 34, 22, 20, n_b) * 4 + (abs(x - 34) < 4 and y > 22) * 1.2))
planks("beam", 32, 2.2, 2.0, nails=False, gap=1)
planks("patch", 32, 2.9, 1.4, nails=False, gap=1)

for v in "ab":
    big, small, st = noise("pl" + v, 32), noise("ps" + v, 4), noise("pt" + v, 16)

    def plaster(x, y):
        hole = big(x, y) + (small(x, y) - 0.5) * 0.2
        if v == "b" and hole > 0.66:
            return "wood", 0 if y % 6 == 5 else 1.5 + small(x, y) * 1.4
        if v == "b" and hole > 0.63:
            return "wood", 0
        crack = abs(math.sin(x * 0.11 + big(y, x) * 9) * 20 - (y - 30)) < 0.7 and st(x, y) > 0.5
        return "plaster", 0 if crack else 0.7 + big(x, y) * 1.5 + (st(x, y) - 0.5) * 1.5 + (small(x, y) - 0.5) * 0.5
    paint("plaster_" + v, 64, 64, plaster)

for v in "ab":
    blocks("brick_" + v, "brick", [(8, [16] * 4)] * 8, 2.3, 1.2)
blocks("brick_soot", "brick", [(8, [16] * 4)] * 8, 1.9, 1.2, soot=2.2)
for v in "ab":
    blocks("damp_" + v, "damp", [(13, [22, 18, 24]), (12, [26, 38]), (14, [19, 25, 20]), (12, [34, 30]), (13, [24, 18, 22])], 2.4, 1.6)
blocks("flag", "damp", [(22, [30, 34]), (20, [24, 40]), (22, [36, 28])], 2.2, 1.1, cloud=0.6)

blocks("wall_a", "stone", [(16, [32, 32]), (16, [28, 36]), (16, [36, 28]), (16, [32, 32])], 2.6, 0.7)
blocks("wall_b", "stone", [(16, [30, 34]), (16, [32, 32]), (16, [26, 38]), (16, [36, 28])], 2.5, 0.7)
paint("sooty", 64, 64, lambda x, y: ("iron", n_b(x, y) * 1.4 + noise("four", 4)(x, y) * 0.8))

n4, n8 = noise("four", 4), noise("eight", 8)
paint("iron", 32, 32, lambda x, y: ("iron", 0.5 + n4(x, y) * 2.4))
paint("edge", 16, 16, lambda x, y: ("grey", 1.6 + n4(x, y) * 2.2))
paint("soot", 32, 32, lambda x, y: ("iron", n4(x, y) * 1.5))
paint("dark", 16, 16, lambda x, y: ("iron", 0))
paint("copper", 16, 16, lambda x, y: ("worn", 1.2 + 3 * math.sin(x / 15 * math.pi) + (n4(x, y) - 0.5)))
paint("leather", 32, 32, lambda x, y: ("worn", 0.6 + n4(x, y) * 2 - (y % 16 == 0)))
paint("clay", 16, 32, lambda x, y: ("brick", 4 if x in (4, 5) and y > 6 else 2.2 + n4(x, y) * 1.4))
paint("wax", 16, 16, lambda x, y: ("grey", 2.4 + n4(x, y) * 1.4))
paint("paper", 32, 32, lambda x, y: ("plaster", 0.6) if y % 5 == 2 and 4 < x < 27 and (x * 13 + y) % 7 else ("grey", 2.5 + n4(x, y)))
paint("flame", 16, 16, lambda x, y: ("fire", 2 if y > 5 else 1))
paint("glow", 32, 32, lambda x, y: ("fire", 1 if y < 24 else 0))
paint("ember", 64, 32, lambda x, y: ("fire", n4(x, y * 2) * 4 - 1.6) if n4(x, y * 2) > 0.42 else ("brick", n8(x, y) * 3))
paint("water", 16, 16, lambda x, y: ("damp", 2.4 + n4(x, y) * 2))
paint("straw", 32, 32, lambda x, y: ("worn", 1 + 3.6 * n4(x * 2 + y, y * 3 - x) + ((x + y * 2) % 5 == 0)))


def cloth(ramp, base):
    return lambda x, y: (ramp, base + n8(x, y) * 1.2 + math.sin(x / 3.2) * 0.6)


paint("linen", 32, 32, cloth("grey", 1.6))
paint("wool", 32, 32, cloth("worn", 0.8))
PATCHES = [(4, 6, 17, 15, "worn", 1.2), (34, 20, 20, 16, "plaster", 1.4), (12, 40, 15, 14, "grey", 0.2), (44, 46, 13, 12, "worn", 2.4)]


def blanket(x, y):
    """A worn grey blanket: four patches of other cloth, each with its row of stitches."""
    fold = math.sin(x / 9 + n8(x, y) * 2) * 0.5
    for a, b, w, h, ramp, base in PATCHES:
        if a <= x < a + w and b <= y < b + h:
            rim = x in (a, a + w - 1) or y in (b, b + h - 1)
            return ("plaster", 3) if rim and (x + y) % 3 == 0 else (ramp, base + fold + n4(x, y) * 0.6 - rim)
    if y % 21 in (0, 1):
        return "grey", 0.6
    return "grey", 1.4 + fold + n4(x, y) * 0.7


paint("blanket", 64, 64, blanket)
n_p = noise("pane", 16, 32, 64)


def pane(x, y):
    """Dirty glass with the pale smog behind it: two lights wide, three high, one stopped with a rag."""
    if x in (0, 15, 16, 31) or y % 21 in (0, 20):
        return "wood", 0
    if x > 16 and y > 42:
        return "worn", 0.8 + n4(x, y) * 1.6
    if (x + y * 2) % 37 < 2:
        return "day", 1
    return ("day", 1) if n_p(x, y) > 0.36 else ("day", 0)


paint("pane", 32, 63, pane)
paint("sky", 32, 32, lambda x, y: ("day", 1))

flag_steps = {c: (r, i) for r in ("damp",) for i, c in enumerate(R[r])}


def flagstone(x, y):
    """The plain flagstones, read back from the atlas."""
    ox, oy, w, h = REGIONS["flag"]
    return flag_steps[px[ox + x % w, oy + y % h][:3]]


n_s = noise("soot pane", 8)


def pane_soot(x, y):
    """Glass streaked with chimney soot, thickest at its foot and corners. A grey, smoky day behind it."""
    if x in (25, 26) or y in (25, 26):
        return "wood", 0
    s = n_s(x, y) * 1.7 + (y / 52) * 1.3 + abs(x - 26) / 26 * 0.7 + (n4(x // 2, y) - 0.5) * 0.7
    return ("grey", 3) if s < 1.45 else ("grey", 2) if s < 2.1 else ("grey", 1) if s < 2.6 else ("iron", 1)


paint("pane_soot", 52, 52, pane_soot)
paint("stave", 64, 40, lambda x, y: ("wood", 0) if x % 8 == 7 else ("wood", 1.5 + (x // 8 * 5 % 3) * 0.5 + (n4(x, y // 3) - 0.5) * 1.6))
paint("barrel_top", 16, 16, lambda x, y: ("wood", 0) if x % 8 == 7 else ("wood", 2 + n4(x // 3, y) * 1.4))
paint("flag_soot", 58, 64, lambda x, y: ("iron", n4(x, y) * 1.6) if math.hypot((x - 8) / 44, (y - 32) / 30) + (n8(x, y) - 0.5) * 0.9 < 0.75 else flagstone(x, y))
paint("canvas", 64, 64, lambda x, y: ("plaster", 0) if y % 32 == 31 or x % 40 == 39 else ("grey", 0.4 + n8(x, y) * 1.5 + ((x + y) % 4 == 0) * 0.4))

img.save(HERE / "atlas.png")
(HERE / "regions.json").write_text(json.dumps(REGIONS, indent=1), encoding="utf-8")
allowed = {c + (255,) for ramp in R.values() for c in ramp} | {(0, 0, 0, 0)}
stray = {c for _, c in img.getcolors(9999)} - allowed
print(len(REGIONS), "regions, shelf", shelf, "stray colours", stray)
bg = Image.new("RGB", (W * 2, H * 2), (70, 0, 70))
big = img.resize((W * 2, H * 2), 0)
bg.paste(big, (0, 0), big)
bg.save(HERE / "atlas_view.png")


# House K across the alley, 6 m wide and 6 m high, 64 pixels to a metre: sooty plaster between dark timber, one lit pane.
K = 384
k = Image.new("RGBA", (K, K))
q = k.load()
fine, big = noise("kf", 4), noise("kb", 32)
for y in range(K):
    for x in range(K):
        c = ("plaster", 0.1 + big(x, y) * 1.3 + (fine(x, y) - 0.5) * 0.9 - (y % 192) / 192 * 0.7)
        t = 0.6 + (fine(x // 3, y) - 0.5) * 1.2
        if x % 96 < 11 or y % 192 < 14 or 92 < y % 192 < 102 or abs((x % 192) - 96 - ((y % 192) - 102)) < 8 and y % 192 > 100:
            c = ("wood", t)
        for wx, wy, lit in ((166, 160, True), (22, 24, False), (310, 218, False), (262, 24, False)):
            dx, dy = x - wx, y - wy
            w, h = (32, 46) if lit else (48, 64)
            if -7 <= dx < w + 7 and -7 <= dy < h + 7:
                c = ("wood", 0.4 + t)
                if 0 <= dx < w and 0 <= dy < h:
                    bar = dx in (w // 2 - 1, w // 2) or dy % (h // 3) == h // 3 - 1
                    # A curtain hangs across the left of the lit one, and someone's jug stands on the sill.
                    if lit:
                        c = ("wood", 0) if bar else ("worn", 3.4 + fine(x, y) * 1.4) if dx < 9 + 2 * math.sin(dy / 7) else ("fire", 0) if dy > 38 or fine(x, y) > 0.72 else ("fire", 1)
                        if 21 <= dx < 28 and dy > 36 or 23 <= dx < 26 and dy > 33: c = ("wood", 0)
                    else:
                        c = ("wood", 0) if bar else ("damp", 0.2 + fine(x, y) * 1.3)
        q[x, y] = R[c[0]][max(0, min(len(R[c[0]]) - 1, int(c[1])))] + (255,)
k.save(HERE / "neighbour.png")


# The forge's floor, 8 m by 7 m in one picture: the flags with the ways people walk, burns by the fire, wet by the tub and coal by the bin.
FW, FH = 512, 448
g = Image.new("RGBA", (FW, FH))
q = g.load()
wide, mid, small = noise("gw", 64, 512, 512), noise("gm", 16, 512, 512), noise("gs", 4, 512, 512)
random.seed("ground")
shift = {(i, j): (random.choice((0, 32)), random.choice((-0.5, 0, 0, 0.4))) for i in range(8) for j in range(7)}
WAYS = [([(5.5, 7.0), (5.9, 5.4), (6.0, 1.0)], 0.52), ([(5.5, 6.6), (4.4, 5.4), (3.5, 4.3), (3.3, 2.6)], 0.42), ([(4.2, 5.3), (1.6, 5.5), (1.1, 6.1)], 0.36), ([(1.7, 5.3), (1.5, 3.4), (1.5, 2.3)], 0.34)]
BURNS = [(1.55, 2.0, 0.62), (2.8, 2.85, 0.42), (1.2, 3.1, 0.3), (3.75, 3.5, 0.2), (4.2, 5.0, 0.13), (4.45, 5.2, 0.1), (2.0, 5.75, 0.14)]
SPOTS = [(random.gauss(2.7, 0.75), random.gauss(2.9, 0.6), random.choice((0.6, 1, 1.5))) for _ in range(120)]


def off_way(x, z):
    best = 9
    for pts, r in WAYS:
        for (a, b), (c, d) in zip(pts, pts[1:]):
            t = max(0, min(1, ((x - a) * (c - a) + (z - b) * (d - b)) / ((c - a) ** 2 + (d - b) ** 2)))
            best = min(best, math.hypot(x - a - t * (c - a), z - b - t * (d - b)) / r)
    return best


for y in range(FH):
    for x in range(FW):
        X, Z = x / 64, y / 64
        sx, tone = shift[x // 64, y // 64]
        ramp, s = flagstone(x % 64 + sx, y % 64)
        joint = s == 0
        rag = (mid(x, y) - 0.5) * 0.9 + (small(x, y) - 0.5) * 0.7
        s += tone if not joint else 0
        w = off_way(X, Z) + rag
        if w < 1:
            # Trodden smooth: the joints fill with dirt and the stone goes pale, most in the middle.
            if joint: ramp, s = "plaster", 0
            elif w < 0.62 and small(x // 2, y) > 0.35: ramp, s = "plaster", s * 0.5 - 0.2
            else: s += 1
        wet = blot(X, Z, 0.5, 3.6, 0.75, lambda *_: mid(x, y))
        if wet > 0.2: ramp, s = "damp", (0 if joint else 1.2 + small(x, y))
        coal = max(blot(X, Z, 0.7, 0.6, 1.0, lambda *_: mid(x, y)), blot(X, Z, 7.1, 0.5, 0.5, lambda *_: mid(x, y)))
        if coal > 0.35 or coal > 0 and small(x, y) > 0.7: ramp, s = "iron", small(x, y) * 1.6
        for bx, bz, r in BURNS:
            b = blot(X, Z, bx, bz, r, lambda *_: mid(x, y))
            if b > 0.38 or b > 0 and small(x, y) > 0.62: ramp, s = "iron", small(x, y) * 1.7 - 0.2
            elif b > 0.1 and s > 1: s -= 1
        q[x, y] = R[ramp][max(0, min(len(R[ramp]) - 1, int(s)))] + (255,)
for a, b, r in SPOTS:
    for y in range(int(b * 64 - r), int(b * 64 + r) + 1):
        for x in range(int(a * 64 - r), int(a * 64 + r) + 1):
            if 0 <= x < FW and 0 <= y < FH: q[x, y] = R["iron"][0] + (255,)
g.save(HERE / "forge_ground.png")
