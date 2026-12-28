"""The night city behind the court's three windows, one picture 29 by 10 m at 48 pixels a metre, and the windows' lead lattice.
python tools/art/story_sets/draw_skyline.py, then build_sets.gd -- court_lattice court_skyline.
Colours are those the painted window had. Places are in the court room's own metres: x east, y up from the floor.
Seen from the hall the windows show about x 0 to 2, 5.5 to 7.5 and 11 to 13. The palace hill stands behind the first, its town
runs down behind the wall to the second, and the foundries smoke behind the third."""
import math, random
from pathlib import Path
from PIL import Image

HERE = Path(__file__).parent
PPM, X0, Y1, W, H = 48, -8.0, 6.0, 1392, 480
SKY = [(30, 40, 62), (46, 58, 80), (72, 76, 88), (110, 90, 78), (150, 102, 66)]
FAR, MID, NEAR, LIT = (30, 32, 44), (21, 23, 34), (13, 15, 24), (196, 120, 48)
IRON = [(26, 28, 33), (40, 43, 49)]
rnd = random.Random(150)


def noise(seed, cell):
    r = random.Random(seed); nx, ny = W // cell + 2, H // cell + 2
    g = [[r.random() for _ in range(nx)] for _ in range(ny)]
    s = lambda t: t * t * (3 - 2 * t)
    def at(x, y):
        a, b = x / cell, y / cell; i, j = int(a), int(b); u, v = s(a - i), s(b - j)
        return (g[j][i] * (1 - u) + g[j][i + 1] * u) * (1 - v) + (g[j + 1][i] * (1 - u) + g[j + 1][i + 1] * u) * v
    return at


im = Image.new("RGB", (W, H)); px = im.load()
n1, n2 = noise(1, 60), noise(2, 24)
for y in range(H):
    for x in range(W):
        # Orange low over the roofs, blue at the head of the window (y 4 m).
        t = (4.0 - (Y1 - y / PPM)) / 2.0 + (n1(x, y) - .5) * .5 + (n2(x, y) - .5) * .3
        px[x, y] = SKY[max(0, min(4, int(t * 5)))]

X = lambda m: round((m - X0) * PPM)
Y = lambda m: round((Y1 - m) * PPM)


def column(x, top, c):
    if 0 <= x < W:
        for y in range(max(0, top), H): px[x, y] = c


def tower(at, wide, top, c, roof=0.0, kind="flat"):
    """A body to `top` metres, and a roof `roof` metres high: spire, gable, dome, battlement or flat."""
    a, b = X(at - wide / 2), X(at + wide / 2); mid, half = (a + b - 1) / 2, max((b - a) / 2, .5)
    for x in range(a, b):
        u = abs(x - mid) / half; up = 0
        if kind in ("spire", "gable"): up = roof * (1 - u)
        elif kind == "dome": up = roof * math.sqrt(max(0, 1 - u * u))
        elif kind == "battlement": up = roof if (x - a) // 3 % 2 == 0 else 0
        column(x, Y(top + up), c)
    if kind == "dome":
        for x in (int(mid), int(mid) + 1): column(x, Y(top + roof + .13), c)


def smoke(at, y, long, lean, wide):
    """A plume that leans east, in the sky's own dark blues."""
    r = random.Random(at * 10)
    x, step = X(at), 0
    while step < long * PPM:
        t = step / (long * PPM); w = (1 + t * wide) * 2.5 + r.random() * 2
        cx, cy = x + lean * PPM * t ** 1.4 + math.sin(step * .11 + at) * 2.5 * t, Y(y) - step
        for j in range(int(cy - w * .7), int(cy + w * .7) + 1):
            for i in range(int(cx - w), int(cx + w) + 1):
                if 0 <= i < W and 0 <= j < H and ((i - cx) / w) ** 2 + ((j - cy) / (w * .7)) ** 2 < 1: px[i, j] = SKY[0] if i < cx + w * .3 else SKY[1]
        step += 3


def ground(points, c):
    for (xa, ya), (xb, yb) in zip(points, points[1:]):
        for x in range(X(xa), X(xb)): column(x, Y(ya + (yb - ya) * (x - X(xa)) / (X(xb) - X(xa))), c)


for at, y, long, lean, wide in ((10.9, 2.75, 2.2, 1.7, 4), (12.35, 3.05, 2.0, 1.9, 5), (14.6, 2.6, 2.3, 1.6, 4), (5.0, 2.2, 1.5, .9, 2.5)): smoke(at, y, long, lean, wide)

# Far: the palace on its rock as the ridge view has it, one great spire with a lower one beside it, and the hill down to the east.
ground([(-8, 1.4), (-3.4, 1.45), (-1.9, 1.5), (-1.4, 1.75), (0, 1.86), (1.6, 1.86), (2.0, 1.75), (3.6, 1.72), (4.6, 1.7), (6.4, 1.65), (9, 1.6), (21, 1.55)], FAR)
for at, wide, top, roof, kind in (
        (-1.25, .22, 1.98, .2, "dome"), (-.8, .16, 2.15, .3, "spire"), (-.4, .3, 1.98, .18, "dome"), (.02, .17, 2.3, .34, "spire"), (.34, .5, 2.12, .1, "battlement"),
        (.62, .26, 2.72, .6, "spire"), (.92, .17, 2.46, .42, "spire"), (1.2, .3, 2.08, .1, "battlement"), (1.5, .13, 2.15, .3, "spire"), (1.86, .3, 1.88, .2, "dome"),
        (2.8, .12, 1.95, .3, "spire"), (3.3, .4, 1.85, .2, "gable"), (4.1, .14, 1.95, .28, "spire"),
        (-3.0, .3, 1.7, .22, "dome"), (-4.6, .16, 1.8, .3, "spire"), (8.4, .14, 2.1, .3, "spire"), (9.5, .5, 1.85, .15, "gable"), (15.8, .16, 2.3, .3, "spire"), (18.0, .4, 2.0, .2, "dome")):
    tower(at, wide, top, FAR, roof, kind)
for x in range(X(-6.4), X(-1.6)):  # The aqueduct that runs to the palace rock.
    if (x - X(-6.4)) % 22 > 15:
        column(x, Y(1.7), FAR)
    for y in range(Y(1.78), Y(1.68)): px[x, y] = FAR

# The roofs below the court in two rows, no two alike. The nearer row is what the high cameras see through the panes.
def roofs(base, c, sizes, uneven):
    x = -8.0
    while x < 21:
        wide = rnd.choice(sizes); kind = rnd.choice(("gable", "gable", "flat", "flat", "spire" if wide < .3 else "gable"))
        top = base - (.3 if x < 2.6 and base > 1.5 else 0) + .18 * math.sin(x * .83 + .4 + base) + .13 * math.sin(x * 2.1) + rnd.uniform(-uneven, uneven)
        tower(x + wide / 2, wide + .03, top, c, {"gable": wide * .45, "flat": 0, "spire": .35}[kind], kind)
        if kind != "spire" and rnd.random() < .4: tower(x + wide * rnd.uniform(.25, .75), .06, top + wide * .3 + .12, c)
        x += wide


roofs(1.62, NEAR, (.22, .3, .38, .5, .66), .18)
for at, wide, top, roof, kind in (
        # The clock tower and the temple dome in the middle window, a watch tower and a tall house beside them.
        (5.95, .3, 2.35, .42, "spire"), (5.62, .34, 1.95, .16, "gable"), (6.95, .74, 1.86, .3, "dome"), (6.5, .1, 2.05, .26, "spire"), (7.42, .1, 1.98, .24, "spire"),
        (1.75, .36, 1.62, .1, "battlement"), (.25, .46, 1.45, .2, "gable"), (3.4, .3, 2.2, .1, "battlement"), (4.75, .24, 2.1, .4, "spire"), (5.0, .13, 2.2, 0, "flat"), (8.9, .4, 2.05, .2, "gable"), (9.9, .22, 2.3, .35, "spire"),
        # The foundries: stacks of uneven height, and two kilns with fat shoulders.
        (10.9, .15, 2.72, 0, "flat"), (11.2, .4, 1.95, .34, "gable"), (11.62, .12, 2.4, 0, "flat"), (12.0, .5, 1.8, .4, "dome"), (12.35, .19, 3.02, 0, "flat"), (12.75, .13, 2.5, 0, "flat"), (13.3, .5, 1.9, .36, "dome"), (14.6, .16, 2.58, 0, "flat"),
        (-2.3, .3, 1.7, .36, "spire"), (-5.2, .4, 1.6, .2, "gable"), (16.9, .3, 2.2, .1, "battlement"), (19.2, .26, 2.1, .4, "spire")):
    tower(at, wide, top, NEAR, roof, kind)
for at, top in ((10.9, 2.72), (12.35, 3.02), (14.6, 2.58), (5.0, 2.2)): tower(at, .22, top - .06, NEAR)

for base, c, sizes in ((1.05, MID, (.3, .45, .6, .8)), (.35, NEAR, (.45, .7, .9))): roofs(base, c, sizes, .14)

# Lit windows, in twos and threes on one floor, fewer in the dark blocks and few on the palace.
for _ in range(1500):
    a, b = rnd.randrange(W - 8), rnd.randrange(Y(3.4), H)
    c = px[a, b]
    if c not in (NEAR, MID, FAR) or (c == FAR and rnd.random() < .55): continue
    block = random.Random((a // 26) * 7919 + (b // 40)).random()
    if block < .35: continue
    for k in range(rnd.choice((1, 1, 2, 3))):
        i = a + k * 4
        if i < W - 1 and all(0 <= b + d < H and px[min(W - 1, max(0, i + e)), b + d] == c for d in (-2, -1, 0, 1) for e in (-2, -1, 0, 1, 2)): px[i, b] = LIT if c != FAR or k == 0 else c
# The clock's face.
for d in range(-2, 3):
    for e in range(-2, 3):
        if d * d + e * e < 6: px[X(5.95) + e, Y(2.2) + d] = SKY[4]

im.save(HERE / "court_skyline.png")
print("court_skyline.png", im.size, sorted(c for _, c in im.getcolors()))

lead = Image.new("RGBA", (96, 160)); lp = lead.load()
for y in range(160):
    for x in range(96):
        if min(x, 95 - x) < 3 or y > 156 or x in (31, 32, 63, 64): lp[x, y] = IRON[0] + (255,)
        elif (x + y) % 16 == 0 or (x - y) % 16 == 0: lp[x, y] = IRON[1] + (255,)
lead.save(HERE / "court_lattice.png")
