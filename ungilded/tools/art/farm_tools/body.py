"""Aldric at work, seen from the side, the front or the back. One set of 3D joints per picture; the painted chest and head follow the lean.
Space is rig.py's: f forward, r to his right, z up, px. The approved side stills of 2026-12-28 are the key poses."""
from wear import *
WAIST = 33
YAW = dict(side=0, front=90, back=-90)
PLANT = dict(side=-2, front=-3, back=-2)        # where his right foot stands, before and all through a clip
LIFT = dict(side=-3, front=-2, back=-3)         # rows that put that sole on row 97, where the stand has it


def step(vw, q):
    """How far he moves forward so the ball of his right foot never leaves its place."""
    x, tip = q['foot_r']; return PLANT[vw] + 6.2 - 6.2 * math.cos(math.radians(tip)) - x


def shear(a, deg, px, py):
    """Turn painted pixels by three whole-pixel shears about (px, py). Every pixel survives, so the clusters do too."""
    t = math.radians(deg); k, s = -math.tan(t / 2), math.sin(t); out = {}
    for y, x in np.argwhere(a > 0):
        u, w = x - px, y - py; u = u + round(k * w); w = w + round(s * u); u = u + round(k * w); out[int(u), int(w)] = a[y, x]
    return out


def lay(f, name, cells, at):
    f.layer(name); ox, oy = int(round(at[0])) + OX, int(round(at[1])) + OY
    for (x, y), c in cells.items():
        if 0 <= x + ox < W and 0 <= y + oy < H: f.a[y + oy, x + ox] = c
    for _ in range(2):      # pinholes left by the shears
        z = f.a; n = [shift(z > 0, *q) for q in ((1, 0), (-1, 0), (0, 1), (0, -1))]
        for y, x in np.argwhere((z == 0) & (sum(m.astype(int) for m in n) >= 3)): z[y, x] = z[y - 1, x] or z[y + 1, x]


def slim(f, name, sh, u, w, P, D, back):
    """rig.arm for the front and the back, as narrow as the sleeves of the painted stand."""
    full = Frame.limb
    def thin(s, pts, r, *a, **k): return full(s, pts, [x * .8 for x in r], *a, **k)
    Frame.limb = thin
    try: return arm(f, name, sh, u, w, P, D, back)
    finally: Frame.limb = full


def fist(f, at, far):
    f.layer('grip'); p = f.P(at); f.stamp(FIST, p[0] - 2.5, p[1] - 2, dict(h='skn1', k='skn2', j='skn3') if far else dict(h='skn0', k='skn1', j='skn2'), 'hkj')


def dots(f, name, pts):
    """Loose pixels, never over row 103 or beside the canvas."""
    f.layer(name)
    for p, c in pts:
        x, y = int(math.floor(p[0])) + OX, int(math.floor(p[1])) + OY
        if 0 < x < W - 1 and 0 < y < H - 1: f.a[y, x] = IDX[c]; f.keep[y, x] = True
