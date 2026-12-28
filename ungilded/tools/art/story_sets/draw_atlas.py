"""Paint the atlas of the story sets (court, tavern, back room, cell), 64 pixels to a metre.

    python tools/art/story_sets/draw_atlas.py

All of it is drawn here from the ramps below. REGIONS is written to regions.json for build_sets.gd.
"""
import json
import math
import random
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parent
W, H = 512, 512
R = {
    "ashlar": "1d212b 282d39 343a47 414855 505764 626975",
    "flag": "181b24 20242f 2a2f3b 353b48 424956 525966",
    "oak": "160f12 211617 2f1f1d 3f2a25 523830 68493c",
    "poor": "1c1613 2b211b 3d3026 504032 645240 7b6751",
    "plaster": "3f372f 51473c 63584a 756959 867967 968974",
    "brick": "241917 35231f 482f29 5b3c33 6e4a3d 82594a",
    "cell": "12171a 1a2124 242c2f 30393b 3e4847 4f5a56",
    "red": "2a0c12 421219 5a1a20 742529 8c3331 a4463d",
    "gold": "3c2915 5e4120 86602c b0843b d2a94f ecd07c",
    "iron": "101115 1a1c21 282b31 3a3e45 50555d 6d737b",
    "pewter": "33363d 4a4e56 666b74 868c94 a9afb4 cfd3d3",
    # Warm grey, because the taverns' room light is blue: the mugs, plates and shelf cups come out grey under it.
    "mug": "3d372d 584f41 786c58 9d8d71 c6b18a f2d5a3",
    "ember": "2a0d0a 5c1a0d a03410 e0641a ffa53a ffe08a",
    "straw": "33281a 4a3a22 65502d 82693a a0844b bc9f62",
    "leather": "1e1512 30211a 453024 5c4231 755642 8f6c55",
    "paper": "5a4e3a 7a6b50 9a8968 b8a682 d2c29c e6d9b8",
    "green": "0f1c18 17302a 21473a 2f624c 4a8567 86b893",
    "blue": "0e1524 16223a 213355 304a74 4b6d98 86a6c4",
    "cloth": "241f22 353034 4a4447 625a59 7c7370 988e86",
}
R = {k: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in v.split()] for k, v in R.items()}
REGIONS = {}
img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
px = img.load()
shelf = [0, 0, 0]


def region(name, w, h):
    if shelf[0] + w > W:
        shelf[0], shelf[1], shelf[2] = 0, shelf[1] + shelf[2], 0
    REGIONS[name] = [shelf[0], shelf[1], w, h]
    shelf[0] += w
    shelf[2] = max(shelf[2], h)
    assert shelf[1] + h <= H, name
    random.seed(name)
    return shelf[0] - w, shelf[1]


def paint(name, w, h, f):
    """f(x, y) gives (ramp, step) or a colour."""
    ox, oy = region(name, w, h)
    for y in range(h):
        for x in range(w):
            ramp, step = f(x, y)
            px[ox + x, oy + y] = R[ramp][max(0, min(5, int(step)))] + (255,)


def noise(seed, cell, w=64, h=64):
    """Wrapping value noise, 0..1."""
    rnd = random.Random(str(seed))
    nx, ny = w // cell, h // cell
    g = [[rnd.random() for _ in range(nx)] for _ in range(ny)]

    def at(x, y):
        fx, fy = x / cell, y / cell
        i, j = int(fx), int(fy)
        u, v = fx - i, fy - j
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        a, b = g[j % ny][i % nx], g[j % ny][(i + 1) % nx]
        c, d = g[(j + 1) % ny][i % nx], g[(j + 1) % ny][(i + 1) % nx]
        return (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v
    return at


def blocks(name, ramp, rows, base=2.4, rough=0.9, joint=0):
    """Courses of cut stone. rows: list of (height, [widths]) that sum to 64."""
    n1, n2 = noise(name, 16), noise(name + "b", 4)
    owner = {}
    y0 = 0
    for r, (hh, widths) in enumerate(rows):
        x0 = (r * 21) % 64
        for k, ww in enumerate(widths):
            tone = random.uniform(-0.55, 0.55)
            for y in range(hh):
                for x in range(ww):
                    if x == ww - 1 or y == hh - 1:
                        s = joint
                    else:
                        s = base + tone + (n1((x0 + x) % 64, y0 + y) - 0.5) * 1.4 + (n2((x0 + x) % 64, y0 + y) - 0.5) * rough
                        if y == 0:
                            s += 0.9
                        elif y == hh - 2:
                            s -= 0.7
                    owner[(x0 + x) % 64, y0 + y] = s
            x0 += ww
        y0 += hh
    paint(name, 64, 64, lambda x, y: (ramp, owner[x, y]))


for v in "ab":
    blocks("ashlar_" + v, "ashlar", [(16, [32, 32]), (16, [28, 36]), (16, [36, 28]), (16, [32, 32])], 2.7, 0.8)
blocks("flag", "flag", [(32, [32, 32]), (32, [32, 32])], 2.6, 0.7)
for v in "ab":
    blocks("cell_" + v, "cell", [(13, [22, 18, 24]), (12, [26, 38]), (14, [19, 25, 20]), (12, [34, 30]), (13, [24, 18, 22])], 2.5, 1.7)
blocks("cellfloor", "cell", [(22, [30, 34]), (20, [24, 40]), (22, [36, 28])], 2.0, 1.6)
blocks("brick", "brick", [(8, [16] * 4)] * 8, 2.5, 1.1)


def planks(name, ramp, wide, base, worn, gap=0, along_x=True, nails=True):
    n, streak = noise(name, 8), noise(name + "s", 4)
    tones = [random.uniform(-0.7, 0.7) for _ in range(64 // wide)]
    cuts = [random.randrange(64) for _ in tones]

    def f(a, b):
        x, y = (a, b) if along_x else (b, a)
        k, e = y // wide, y % wide
        if e == wide - 1:
            return ramp, gap
        if x == cuts[k]:
            return ramp, 0.6
        s = base + tones[k] + (streak((x // 3) % 64, y) - 0.5) * worn + (n(x, y) - 0.5) * 0.9
        if e == 0:
            s += 0.7
        if nails and e == wide // 2 and (x - cuts[k]) % 64 in (3, 61):
            return "iron", 1
        return ramp, s
    paint(name, 64, 64, f)


planks("oakfloor", "oak", 16, 2.4, 1.2)
for v in "ab":
    planks("poorfloor_" + v, "poor", [11, 13][v == "b"] if False else 16 if v == "a" else 8, 2.5, 2.2)
planks("boards", "poor", 16, 2.1, 2.0, along_x=False)
planks("beam", "poor", 32, 2.0, 2.4, gap=1, nails=False)
planks("oakbeam", "oak", 32, 2.6, 1.5, gap=1, nails=False)


def panel(x, y):
    # Two sunk panels to a metre, with a lit lower lip.
    u, v = x % 32, y
    if v < 5:
        return "oak", 4 if v < 2 else 2.5
    if u < 4 or u >= 28 or v < 10 or v >= 58:
        return "oak", 3 + (noise_p(x, y) - 0.5) * 1.2
    if u == 4 or v == 10:
        return "oak", 0
    if u == 27 or v == 57:
        return "oak", 4
    return "oak", 1.7 + (noise_p(x, y) - 0.5) * 1.3


noise_p = noise("panel", 4)
paint("panel", 64, 64, panel)

for v in "ab":
    big, small, stain = noise("pl" + v, 32), noise("pls" + v, 4), noise("plt" + v, 16)
    laths = v == "b"

    def plaster(x, y):
        hole = big(x, y) + (small(x, y) - 0.5) * 0.25
        if laths and hole > 0.7:
            return ("poor", 0.2 if y % 6 == 5 else 1.8 + small(x, y))
        if laths and hole > 0.67:
            return "plaster", 0.6
        crack = abs(math.sin(x * 0.11 + big(y, x) * 9) * 20 - (y - 30)) < 0.7 and stain(x, y) > 0.5
        return "plaster", 0.8 if crack else 1.3 + big(x, y) * 2.0 + (stain(x, y) - 0.5) * 1.8 + (small(x, y) - 0.5) * 0.7
    paint("plaster_" + v, 64, 64, plaster)

n_c = noise("carpet", 4)


def carpet(x, y):
    e = min(x, 63 - x)
    if e < 2:
        return "red", 0.5
    if e in (4, 5):
        return "gold", 2 + n_c(x, y) * 1.4
    if e in (9,):
        return "gold", 1.4
    d = abs((x - 31.5)) + abs((y % 32) - 15.5)
    if 9 < d < 11 and e > 10:
        return "red", 3.6
    return "red", 1.7 + n_c(x, y) * 1.3


paint("carpet", 64, 64, carpet)


def banner(x, y):
    """Brick-red cloth with the scales of the court, gold hem, two folds."""
    fold = math.sin(x / 64 * math.pi * 3 + 0.6) * 1.1
    tail = 118 - abs(x - 31.5) * 0.55
    if y > tail:
        return "red", 0
    if y > tail - 5 or min(x, 63 - x) < 3:
        return "gold", 2.2 + fold * 0.7
    cx, cy = x - 31.5, y - 50
    post = abs(cx) < 1.6 and -20 < cy < 22
    beam = abs(cy + 16 - abs(cx) * 0.1) < 1.6 and abs(cx) < 20
    pans = any(abs(math.hypot(cx - s * 18, (cy - 2) * 1.0)) < 7.5 and cy > 2 for s in (-1, 1))
    cords = any(abs(abs(cx - s * 18) - (cy + 15) * 0.42) < 0.9 and -15 < cy < 3 for s in (-1, 1))
    foot = 20 < cy < 24 and abs(cx) < 9
    if post or beam or pans or cords or foot:
        return "gold", 3.2 + fold * 0.6
    return "red", 2.3 + fold


paint("banner", 64, 128, banner)

n_w, n_w2 = noise("smog", 32, 64, 160), noise("smog2", 16, 64, 160)
STACKS = [(6, 9, 96), (18, 5, 82), (30, 12, 112), (45, 6, 90), (55, 8, 104)]


def window(x, y):
    """Leaded glass, the city's smog behind it, lit dull orange from the foundries below."""
    if min(x, 63 - x) < 3 or y > 156 or x in (31, 32):
        return (R["iron"][1])
    if (x + y) % 16 == 0 or (x - y) % 16 == 0:
        return (R["iron"][2])
    roof = min([128 + 6 * math.sin(x * 0.4)] + [t for s, w, t in STACKS if s <= x < s + w])
    if y > roof:
        return (13, 15, 24) if (x * 7 + y * 3) % 41 else (196, 120, 48)
    t = y / 128 + (n_w(x, y) - 0.5) * 0.5 + (n_w2(x, y) - 0.5) * 0.3
    stops = [(30, 40, 62), (46, 58, 80), (72, 76, 88), (110, 90, 78), (150, 102, 66)]
    return stops[max(0, min(4, int(t * 5)))]


ox, oy = region("window", 64, 160)
for y in range(160):
    for x in range(64):
        px[ox + x, oy + y] = window(x, y) + (255,)

n_e, n_i = noise("ember", 4), noise("iron", 4)
paint("ember", 64, 32, lambda x, y: ("ember", n_e(x, y * 2 % 64) * 6.4 - 0.9))
paint("iron", 32, 32, lambda x, y: ("iron", 1.6 + n_i(x, y) * 2.2))
paint("gold", 16, 16, lambda x, y: ("gold", 2 + n_i(x, y) * 2.4))
paint("pewter", 16, 16, lambda x, y: ("mug", 1 + 3.4 * math.sin(x / 15 * math.pi) + n_i(x, y)))
paint("steel", 16, 16, lambda x, y: ("pewter", 5 if y < 5 else 3 if y < 8 else 2))
paint("leather", 32, 32, lambda x, y: ("leather", 1.6 + n_i(x, y) * 2 - (y % 16 == 0)))
paint("cloth", 32, 32, lambda x, y: ("cloth", 1.6 + n_i(x, y) * 1.6 + math.sin(x / 3)))
paint("paper", 32, 32, lambda x, y: ("paper", 1.5 if y % 5 == 2 and 4 < x < 27 and (x * 13 + y) % 7 else 3.2 + n_i(x, y)))
paint("map", 32, 32, lambda x, y: ("leather", 2) if abs(math.sin(x * 0.3) * 6 + 14 - y) < 1 or abs(x - 20 - math.sin(y * 0.4) * 3) < 1 else ("paper", 2.4 + n_i(x, y) * 1.4))
paint("green", 16, 32, lambda x, y: ("green", 4.6 if x in (4, 5) and y > 8 else 2 + n_i(x, y)))
paint("blue", 16, 32, lambda x, y: ("blue", 4.6 if x in (4, 5) and y > 8 else 2 + n_i(x, y)))
paint("clay", 16, 32, lambda x, y: ("brick", 5 if x in (4, 5) and y > 8 else 3 + n_i(x, y)))
paint("wax", 16, 16, lambda x, y: ("paper", 3.6 + n_i(x, y) * 1.4))
paint("flame", 16, 16, lambda x, y: ("ember", 5 if y > 5 else 4))
paint("dark", 16, 16, lambda x, y: ("iron", 0))
n_s = noise("straw", 4)
paint("straw", 32, 32, lambda x, y: ("straw", 5 * n_s((x * 2 + y) % 64, (y * 3 - x) % 64) + ((x + y * 2) % 5 == 0)))
paint("soot", 32, 32, lambda x, y: ("iron", 0.4 + n_i(x, y) * 1.4))
paint("night", 32, 32, lambda x, y: ("blue", 0.6 + n_i(x, y) * 0.9))
paint("glow", 32, 32, lambda x, y: ("ember", 3.4 + y / 32 * 1.4))
paint("ale", 16, 16, lambda x, y: ("gold", 2.6 + (n_i(x, y) > 0.55) * 1.6))

# The tavern's street window at night, a street lamp outside to the lower left, and the round pane in the street door.
# It is not lit in the game but shines as painted, so these are dark: the lamps inside must stay the brighter.
GLASS = {"a": (92, 54, 15), "p": (93, 48, 29), "r": (84, 32, 34), "y": (108, 75, 33)}      # amber, peach, rose, pale yellow
LEAD = (10, 8, 11)
# Straight cuts through 84 x 54: each pane is a colour and its corners. Neighbours share corners.
PANES = [("p", (0, 0), (19, 0), (24, 21), (0, 17)), ("a", (19, 0), (41, 0), (37, 16), (24, 21)), ("y", (41, 0), (62, 0), (58, 23), (37, 16)),
         ("r", (62, 0), (84, 0), (84, 15), (58, 23)), ("y", (0, 17), (24, 21), (16, 37), (0, 34)), ("r", (24, 21), (37, 16), (44, 36), (31, 42), (16, 37)),
         ("p", (37, 16), (58, 23), (62, 38), (44, 36)), ("a", (58, 23), (84, 15), (84, 35), (62, 38)), ("a", (0, 34), (16, 37), (20, 54), (0, 54)),
         ("p", (16, 37), (31, 42), (36, 54), (20, 54)), ("y", (31, 42), (44, 36), (62, 38), (57, 54), (36, 54)), ("p", (62, 38), (84, 35), (84, 54), (57, 54))]


def edge(x, y, p, q):
    """How far a point is inside the line from p to q, clockwise on the page."""
    return ((q[0] - p[0]) * (y - p[1]) - (q[1] - p[1]) * (x - p[0])) / math.hypot(q[0] - p[0], q[1] - p[1])


def leaded(x, y):
    for n, (colour, *corners) in enumerate(PANES):
        inside = min(edge(x + .5, y + .5, p, q) for p, q in zip(corners, corners[1:] + corners[:1]))
        if inside < 0:
            continue
        if inside < 1.1:
            return LEAD
        lamp = .62 + .75 * max(0, 1 - math.hypot(x - 20, (y - 36) * 1.2) / 58)
        shade = (.93 + .14 * (n * 5 % 7) / 6) * round(lamp * 12) / 12 * (1.08 if n_i(x // 2 % 64, y // 2) > .62 else 1)
        return tuple(min(255, int(v * shade)) for v in GLASS[colour])
    return LEAD


ox, oy = region("leaded", 84, 54)
for y in range(54):
    for x in range(84):
        px[ox + x, oy + y] = leaded(x, y) + (255,)
ox, oy = region("roundel", 18, 18)
for y in range(18):
    for x in range(18):
        dx, dy = abs(x - 8.5), abs(y - 8.5)
        ring = math.hypot(dx, dy)
        c = LEAD if 4 < ring < 5.2 or (ring >= 5.2 and abs(dx - dy) < .8) else GLASS["r"] if ring <= 4 else GLASS["a" if dx > dy else "y"]
        px[ox + x, oy + y] = tuple(int(v * .85) for v in c) + (255,)
R["copper"] = [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in "2a1612 45241a 6b3a26 8f5233 b06f45 cc9468".split()]
paint("copper", 32, 32, lambda x, y: ("copper", 1.7 + n_i(x, y) * 1.8 + (1.2 if x % 16 in (3, 4) else 0)))
# Field stone: rough blocks for the arch, courses of it for the foot of the walls.
paint("rough", 32, 32, lambda x, y: ("cloth", 2.2 + (n_i(x, y) - .5) * 2.2 + (y == 0)))
blocks("rubble", "cloth", [(13, [22, 18, 24]), (12, [26, 38]), (14, [19, 25, 20]), (12, [34, 30]), (13, [24, 18, 22])], 2.0, 1.7)


# New pictures go below this line, so that the ones above keep their place and their pixels.
# The tavern's floor: four boards of 25 cm with no ends. The two strips beside it are a board's first and last 12 cm, with the gap and the nails.
def grain(seed):
    rnd = random.Random(seed)
    runs = [[rnd.random() for _ in range(8)] for _ in range(32)]
    return lambda x, y: runs[y // 2 % 32][(x + y // 2 * 7) // 16 % 8]


grain_t = grain("tavfloor")


def board(x, y, end=""):
    if y % 16 == 15 or end == "start" and x == 0:
        return "poor", 1
    if y % 16 in (4, 11) and (end == "start" and x == 3 or end == "stop" and x == 4):
        return "poor", 1
    return "poor", 3.3 + (grain_t(x, y) - .5) * .9 + (.6 if y % 16 == 0 else 0)


paint("tavfloor", 128, 64, board)
paint("tavstart", 8, 64, lambda x, y: board(x, y, "start"))
paint("tavstop", 8, 64, lambda x, y: board(x, y, "stop"))


# A notice, 31 x 41 cm. Its lines are strokes, not letters.
def notice(x, y):
    if x in (0, 19) or y in (0, 25):
        return "paper", 1.6 + n_i(x, y)
    if (x - 13) ** 2 + (y - 21) ** 2 < 5:
        return "red", 2.4
    if y == 4 and 4 <= x <= 15 or y == 5 and x in (4, 7, 8, 11, 14):
        return "paper", 0
    if y in (9, 12, 15, 18) and 3 <= x <= {9: 16, 12: 14, 15: 16, 18: 8}[y] and (x * 5 + y) % 7 > 1:
        return "paper", 1
    return "paper", 3.1 + n_i(x, y) * 1.3


paint("notice_top", 20, 18, notice)
paint("notice_foot", 20, 8, lambda x, y: notice(x, y + 18))
R["oldiron"] = [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in "1f2126 34373d 4d5158 6a6f76 5e3a2a 7a4d36".split()]
paint("oldiron", 32, 32, lambda x, y: ("oldiron", 4 + (n_i(y, x) > .85) if n_i(x, y) > .84 else 1.5 + n_i(y, x) * 1.3 + (y < 10) * .7))
# The Father's dagger keeps the cold steel.
paint("blade", 16, 16, lambda x, y: ("pewter", 1 + 3.4 * math.sin(x / 15 * math.pi) + n_i(x, y)))

img.save(HERE / "atlas.png")
(HERE / "regions.json").write_text(json.dumps(REGIONS, indent=1), encoding="utf-8")
bg = Image.new("RGB", (W * 2, H * 2), (70, 0, 70))
big = img.resize((W * 2, H * 2), 0)
bg.paste(big, (0, 0), big)
bg.save(HERE / "atlas_view.png")
print(len(REGIONS), shelf)
