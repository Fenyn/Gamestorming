"""The statues that hold up from every side: the robed lamp bearers, the tomb guards, the ram-headed swordsmen and the cobra throne.

The front of a body may keep the flat picture. Sides, backs, heads, horns and robes are modelled and painted here.
"""
import math

import numpy as np

import draw_rooms as R
from room_cuts import Cut, ball, box, patch, prop, puff, tones, turn

STONE, GOLD, RED = R.STONE, R.STAVE, R.CLAY
GREY = "1c2a2e 2b3c40 3b5054 4d6568 617a7b 768f8e 8ea5a1 aabdb6"
SAND = "5b3a2c 77503a 936747 ad8054 c39763 d3ab74 e0bf8b eed7ab"
BLACK = "121a1c 1c2628 283436 344345 425254 516264 647576 7d8d8d"
GILT = "5a2c12 7d4216 a05c1a be7a22 d6962e e6b045 f2c96a fbe29c"
BLOOD = "3a0a0a 5c0d0d 860f10 b01414 d81c1c f03a30 ff6a55 ffa58c"


def spread(points):
    """Heights and values joined by a smooth line."""
    xs, ys = zip(*points)
    return lambda t: float(np.interp(t, xs, ys))


def loft(m, rings, paint, seed=0, sides=12, fold=None, close=(True, True), size=None, hang=None):
    """Skin over rings of (middle, half axis across, half axis up). A ring runs from the up axis round by the across axis.
    `fold(ring, angle)` scales the reach, for cloth, and `hang(ring, angle)` moves a point up or down. Painted top ring first."""
    C = [tuple(np.array(v, float) for v in ring) for ring in rings]
    pts = []
    for i, (c, u, v) in enumerate(C):
        row = []
        for k in range(sides):
            a = k / sides * math.tau
            f = fold(i / (len(C) - 1), a) if fold else 1
            row.append(c + (u * math.sin(a) + v * math.cos(a)) * f + ((0, hang(i / (len(C) - 1), a), 0) if hang else 0))
        pts.append(row)
    P = np.array(pts)
    normals = np.zeros_like(P)
    for i in range(len(C)):
        for k in range(sides):
            along = P[min(i + 1, len(C) - 1)][k] - P[max(i - 1, 0)][k]
            round_ = P[i][(k + 1) % sides] - P[i][k - 1]
            n = np.cross(along, round_)
            if np.dot(n, P[i][k] - C[i][0]) < 0:
                n = -n
            normals[i][k] = n / max(1e-9, np.linalg.norm(n))
    long = [0.0]
    for i in range(1, len(C)):
        long.append(long[-1] + max(1e-4, float(np.linalg.norm(P[i] - P[i - 1], axis=1).mean())))
    girth = max(float(np.linalg.norm(np.roll(row, -1, 0) - row, axis=1).sum()) for row in P)
    spot = patch(paint, *(size or (max(6, round(girth * R.PPM / 4) * 4), max(4, round(long[-1] * R.PPM / 4) * 4))), seed)
    for i in range(len(C) - 1):
        for k in range(sides):
            q = [(i, k), (i, k + 1), (i + 1, k + 1), (i + 1, k)]
            p = [P[a][b % sides] for a, b in q]
            uv = [(b / sides, long[a] / long[-1]) for a, b in q]
            n = [normals[a][b % sides] for a, b in q]
            for t in ((0, 1, 2), (0, 2, 3)):
                if min(np.linalg.norm(p[t[j]] - p[t[(j + 1) % 3]]) for j in range(3)) > 1e-5:
                    m.tri([p[j] for j in t], [uv[j] for j in t], spot, [n[j] for j in t])
    for end, want in ((0, close[0]), (-1, close[1])):
        if want:
            c = C[end][0]
            out = c - C[1 if end == 0 else -2][0]
            v = 0.02 if end == 0 else 0.98
            for k in range(sides):
                p = (c, P[end][k], P[end][(k + 1) % sides])
                if min(np.linalg.norm(p[j] - p[(j + 1) % 3]) for j in range(3)) > 1e-5:
                    m.tri(p, ((k / sides, v),) * 3, spot, [out] * 3)


def upright(rows):
    """Level rings from (height, half width, half depth, forward)."""
    return [((0, y, z), (w, 0, 0), (0, 0, -d)) for y, w, d, z in rows]


def worn(w, h, rng):
    """Weathered carved stone, a little darker towards its foot."""
    s = R.mottle(w, h, 4.3, rng, 6) + np.linspace(0.5, -0.5, h)[:, None]
    for _ in range(max(1, w * h // 700)):
        s[int(rng.integers(0, h)), int(rng.integers(0, w))] -= 1.6
    return STONE, s


FOLDS = 9


def cloth_reach(deep):
    """Folds that open towards the hem, uneven round the robe."""
    def reach(t, a):
        wave = math.cos(a * FOLDS + 0.7 * math.sin(a * 2)) + 0.35 * math.cos(a * 4 + 1)
        return 1 + deep * max(0, t - 0.12) / 0.88 * wave
    return reach


def robe(w, h, rng):
    """The same folds as the modelled ones: light on each ridge, dark in each hollow."""
    a = (np.arange(w) + 0.5) / w * math.tau
    wave = np.cos(a * FOLDS + 0.7 * np.sin(a * 2)) + 0.35 * np.cos(a * 4 + 1)
    t = (np.arange(h) / h)[:, None]
    s = 4.1 + wave[None] * (0.35 + 1.5 * t) + 0.6 * (R.noise(w, h, 7, rng) - 0.5)
    s[-3:] -= 1.2
    s[-5:-3] += 0.6
    return STONE, s


def cape(w, h, rng):
    ramp, s = robe(w, h, rng)
    s[-1:] = 1.2
    s[-3:-1] += 1
    return ramp, s


def cowl(w, h, rng):
    """The hood from its rim to its back: soft creases that run with the rim."""
    s = R.mottle(w, h, 4.6, rng, 6)
    y = np.arange(h)[:, None] + 2.0 * np.sin(np.arange(w) / w * math.tau * 2)[None]
    s[(y % 9) < 1.2] -= 1.1
    s[((y % 9) >= 1.2) & ((y % 9) < 2.4)] += 0.8
    s[:2] = 6.6
    s[2:3] = 2
    return STONE, s


def shade(w, h, rng):
    return STONE, np.full((h, w), 0.4) + 0.5 * (R.noise(w, h, 5, rng) > 0.6)


def visage(w, h, rng):
    """A face deep in a hood. The strip goes once round the head, with the face in the middle."""
    s = np.full((h, w), 2.2)
    X, Y = np.meshgrid((np.arange(w) + 0.5) / w * 4 - 2, (np.arange(h) + 0.5) / h)
    s[np.abs(X) < 0.75] = 4.4
    s[(np.abs(X) < 0.75) & (Y < 0.3)] = 2.4                     # the hood's shadow on the brow
    s[(np.abs(X) < 0.12) & (Y > 0.36) & (Y < 0.62)] = 6.0          # nose
    s[(np.abs(np.abs(X) - 0.36) < 0.2) & (np.abs(Y - 0.45) < 0.05)] = 0.6
    s[(np.abs(np.abs(X) - 0.45) < 0.18) & (np.abs(Y - 0.6) < 0.06)] = 4.2
    s[(np.abs(X) < 0.26) & (np.abs(Y - 0.74) < 0.035)] = 1.1
    s[(np.abs(X) < 0.2) & (np.abs(Y - 0.84) < 0.05)] = 4.2
    return STONE, s


def frame(m, at, yaw=0.0, pitch=0.0, roll=0.0):
    """Go into a part's own space; returns the place to go back to."""
    base, o = m.place
    inner, move = turn(yaw, pitch, roll, at)
    m.place = (base @ inner, o + base @ move)
    return base, o


def lamp_bearers():
    """A robed, hooded figure on a stepped plinth. It bows its head over a wide cup in its hands."""
    for name, side in (("left", -1), ("right", 1)):
        path = f"crypt/statue_{name}"
        m = prop(path, 2.1, False, "statues")
        X = (lambda x: 50 - x) if side > 0 else (lambda x: x)
        B = lambda x0, y0, x1, y1: (min(X(x0), X(x1)), y0, max(X(x0), X(x1)), y1)
        tones[STONE] = GREY
        low, foot = Cut(path, *B(3, 113, 47, 122)), Cut(path, *B(7, 105, 43, 114))
        box(m, (0.82, 0.11, 0.82), (0, 0, 0), low, low, worn)
        box(m, (0.66, 0.24, 0.66), (0, 0.11, 0), foot, foot, worn, taper=(0.96, 0.96))
        m.place = turn(side * 48, at=(0, 0.35, 0))
        hem = [(1.0, 0.142, 0.12, 0.0), (0.86, 0.15, 0.13, 0.0), (0.66, 0.18, 0.165, 0.0), (0.42, 0.213, 0.2, 0.0), (0.2, 0.24, 0.23, 0.01), (0.05, 0.27, 0.265, 0.015), (0.0, 0.262, 0.257, 0.015)]
        loft(m, upright(hem), robe, 0, 30, cloth_reach(0.085))
        loft(m, upright([(1.25, 0.12, 0.09, 0.0), (1.14, 0.16, 0.125, 0.0), (0.98, 0.143, 0.122, 0.0)]), worn, 1, 12)
        loft(m, upright([(1.035, 0.153, 0.133, 0.0), (1.015, 0.165, 0.145, 0.0), (0.985, 0.153, 0.133, 0.0)]), worn, 2, 12)       # the cord
        for x, long in ((0.03, 0.42), (0.065, 0.34)):
            R.bar(m, (x, 1.0, 0.142), (x + 0.02, 1.0 - long, 0.215), 0.026, worn, 1)
        # A short cape over the shoulders, then the hood.
        loft(m, upright([(1.4, 0.07, 0.075, -0.01), (1.33, 0.1, 0.095, -0.005), (1.27, 0.165, 0.125, 0.0), (1.19, 0.205, 0.155, 0.0), (1.1, 0.215, 0.17, 0.0)]), cape, 0, 24, cloth_reach(0.05), (True, False))
        back = frame(m, (0, 1.46, 0.035), pitch=9)
        rim = [(0.135, 0.112, 0.165, 0.0), (0.105, 0.133, 0.187, 0.0), (0.03, 0.142, 0.19, 0.0), (-0.05, 0.13, 0.17, -0.005), (-0.12, 0.092, 0.125, -0.03), (-0.165, 0.035, 0.05, -0.05)]
        peak = lambda t, a: 1 - 0.13 * max(0, math.cos(a)) * abs(math.sin(a)) * 2 + 0.05 * max(0, math.cos(a)) ** 6
        rings = [((0, y, z), (w, 0, 0), (0, h, 0)) for z, w, h, y in rim]
        loft(m, rings, cowl, 0, 16, peak, (False, True))
        inner = [((0, 0, 0.135), (0.112, 0, 0), (0, 0.165, 0)), ((0, 0, 0.115), (0.092, 0, 0), (0, 0.143, 0)), ((0, 0, 0.0), (0.09, 0, 0), (0, 0.14, 0))]
        loft(m, inner[:2], worn, 3, 16, peak, (False, False))
        loft(m, inner[1:], shade, 0, 16, peak, (False, True))
        loft(m, upright([(0.12, 0.03, 0.03, 0.03), (0.09, 0.062, 0.06, 0.04), (0.02, 0.076, 0.078, 0.05), (-0.05, 0.064, 0.072, 0.054), (-0.115, 0.03, 0.042, 0.06)]), visage, 0, 12)
        m.place = back
        for s in (-1, 1):
            shoulder, elbow, wrist = np.array((s * 0.165, 1.2, 0.0)), np.array((s * 0.225, 0.95, 0.09)), np.array((s * 0.075, 1.06, 0.33))
            R_limb(m, [shoulder, (shoulder + elbow) / 2 + (s * 0.012, 0, 0), elbow], [0.07, 0.078, 0.08], worn, 9)
            # The sleeve hangs open below the wrist.
            way = (wrist - elbow) / np.linalg.norm(wrist - elbow)
            out = np.cross((0, 1, 0), way)
            out /= np.linalg.norm(out)
            up = np.cross(way, out)
            rings = []
            for t, r, hang in ((0.0, 0.075, 0.0), (0.35, 0.078, 0.02), (0.7, 0.085, 0.055), (1.0, 0.09, 0.1)):
                rings.append((elbow + (wrist - elbow) * t - np.array((0, hang * 0.75, 0)), out * r, up * (r + hang * 0.7)))
            loft(m, rings[::-1], sleeve, 0, 12, None, (False, True))
            mouth = rings[-1]
            inner = tuple(a * 0.55 + b * 0.45 for a, b in zip(rings[-1], rings[-2]))
            lip = (mouth[0] + way * 0.004, mouth[1] * 0.84, mouth[2] * 0.86)
            loft(m, [mouth, lip], worn, 1, 12, None, (False, False))
            loft(m, [lip, (inner[0], inner[1] * 0.72, inner[2] * 0.74)], shade, 1, 12, None, (False, True))
            R_limb(m, [wrist - way * 0.05, wrist + (0, 0.01, 0.03), (s * 0.05, 1.1, 0.4)], [0.034, 0.036, 0.028], worn, 7)
        m.place = (m.place[0], m.place[1] + m.place[0] @ np.array((0, 1.07, 0.41)))
        m.lathe([(0.17, 0.118), (0.13, 0.112), (0.07, 0.08), (0.035, 0.03), (0.0, 0.026), (-0.035, 0.055), (-0.05, 0.058)], 12, worn, 4)
        m.lathe([(0.17, 0.098), (0.171, 0.118)], 12, worn, 5, smooth=False)
        m.lathe([(0.17, 0.098), (0.1, 0.075)], 12, shade, 2, inward=True)
        m.disc(0.11, 0.08, 12, shade, 3)
        m.place = turn()


def sleeve(w, h, rng):
    s = R.mottle(w, h, 4.3, rng, 6)
    y = np.arange(h)[:, None] + 3.0 * np.cos(np.arange(w) / w * math.tau)[None]
    s[(y % 7) < 1.1] -= 1.3
    s[((y % 7) >= 1.1) & ((y % 7) < 2.3)] += 0.7
    s[:2] = 6.4
    return STONE, s


def R_limb(m, points, radii, paint, sides=8, seed=1, flat=1.0):
    """A limb through the points with a rounded end."""
    P = [np.array(p, float) for p in points]
    rings = []
    for i, (p, r) in enumerate(zip(P, radii)):
        d = P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]
        d = d / np.linalg.norm(d)
        a = np.cross(d, (0, 0, 1) if abs(d[2]) < 0.95 else (0, 1, 0))
        a = a / np.linalg.norm(a)
        b = np.cross(d, a)
        if not rings:
            rings.append((p - d * r * 0.6, a * r * 0.55, b * r * 0.55 * flat))
        rings.append((p, a * r, b * r * flat))
        if i == len(P) - 1:
            rings.append((p + d * r * 0.6, a * r * 0.55, b * r * 0.55 * flat))
    loft(m, rings, paint, seed, sides)


# ---- the tomb's guards

def skin(w, h, rng):
    """Bare carved stone for sides and limbs."""
    s = R.mottle(w, h, 4.6, rng, 7) + np.linspace(0.4, -0.4, h)[:, None]
    return STONE, s


def spine(w, h, rng):
    """A back from the shoulders to the belt: shoulder blades, the groove of the spine, ribs."""
    ramp, s = skin(w, h, rng)
    X, Y = np.meshgrid((np.arange(w) + 0.5) / w * 2 - 1, (np.arange(h) + 0.5) / h)
    s[np.abs(X) < 1.6 / w * 1.2] = 1.8
    s[(np.abs(np.abs(X) - 0.11) < 0.06)] += 0.9
    edge = np.abs(np.hypot((np.abs(X) - 0.36) / 0.26, (Y - 0.28) / 0.24) - 1) < 0.13
    s[edge & (Y > 0.24)] = 2
    s[np.hypot((np.abs(X) - 0.36) / 0.2, (Y - 0.25) / 0.17) < 1] += 0.8
    s[(np.abs(Y - 0.72 - 0.1 * np.abs(X)) < 0.02) & (np.abs(X) > 0.2)] -= 1.4
    return ramp, s


def chest(w, h, rng):
    """Round the trunk from the neck to the belt. The back is at the strip's ends and the breast in its middle."""
    ramp, s = skin(w, h, rng)
    a = (np.arange(w) + 0.5) / w
    X, Y = np.meshgrid(np.abs(a - 0.5) * 4, (np.arange(h) + 0.5) / h)           # 0 the breastbone, 1 the side, 2 the spine
    line = 2.2 / w * 2
    front, rear = X < 0.95, X > 1.05
    s[front & (X < line) & (Y > 0.2)] = 1.9
    s[front & (np.abs(Y - 0.5 + 0.09 * X) < 0.018) & (X < 0.72)] = 1.6           # under the breast
    s[front & (Y > 0.27) & (Y < 0.46) & (X > 0.06) & (X < 0.6)] += 0.8
    for y in (0.62, 0.74, 0.86):
        s[front & (np.abs(Y - y) < 0.014) & (X < 0.36)] = 2.2
    s[front & (np.abs(X - 0.38) < line * 0.7) & (Y > 0.55)] = 2.6
    s[front & (X > 0.06) & (X < 0.32) & (Y > 0.54) & (np.abs((Y - 0.56) % 0.12 - 0.04) < 0.03)] += 0.7
    for y in (0.6, 0.68, 0.76):
        s[(X > 0.6) & (X < 1.35) & (np.abs(Y - y - 0.08 * np.abs(X - 1)) < 0.011)] -= 1.1
    B = 2 - X
    s[rear & (B < line)] = 1.8
    s[rear & (B > line) & (B < 0.2) & (Y > 0.3)] += 0.7
    blade = np.hypot((B - 0.46) / 0.3, (Y - 0.36) / 0.17)
    s[rear & (blade < 0.88)] += 0.7
    s[rear & (np.abs(blade - 1) < 0.1) & (Y > 0.34)] = 2.3
    return ramp, s


def linen(w, h, rng):
    """Pleats all the way round a kilt, in the statue's cloth colour."""
    k = np.arange(w) % 6
    s = 4.2 + np.where(k < 1, -1.8, np.where(k < 3, 1.1, 0))[None] * np.linspace(0.5, 1, h)[:, None] + 0.4 * (R.noise(w, h, 6, rng) - 0.5)
    s[-2:] = 1.6
    s[-4:-2] += 0.9
    return RED, s


def thatched(w, h, rng):
    """A kilt of torn strips."""
    ramp, s = skin(w, h, rng)
    for x in range(0, w, 3):
        s[int(h * rng.uniform(0.05, 0.4)):, min(w - 1, x + int(rng.integers(0, 2)))] -= 1.7
    s[-2:] -= 1
    return ramp, s


def belt(w, h, rng):
    s = np.full((h, w), 5.5) + 0.5 * (R.noise(w, h, 6, rng) - 0.5)
    s[-2:] = 2
    s[:1] = 7
    return STONE, s


def buckle(w, h, rng):
    s = np.full((h, w), 5.6)
    s[:, :1] = s[:, -1:] = s[-1:] = 2
    s[2:-2, 2:-2] = 6.6
    s[3:-2, 3:-2] = 4.4
    return STONE, s


def sash(w, h, rng):
    s = np.full((h, w), 4.6)
    s[:, :1] = s[:, -1:] = s[-1:] = 1.6
    s[:, w // 3] = s[:, w - 1 - w // 3] = 2.4
    return RED, s


def scarf(w, h, rng):
    s = R.mottle(w, h, 4.6, rng, 6)
    y = np.arange(h)[:, None] + 2.0 * np.cos(np.arange(w) / w * math.tau)[None]
    s[(y % 6) < 1.1] = 2.0
    return RED, s


def shaft(w, h, rng):
    return RED, np.full((h, w), 2.6) + 0.7 * (R.noise(w, h, 5, rng) - 0.5)


def shin(w, h, rng):
    """Round a leg: thigh, knee cap and shin in the strip's middle, the hollow of the knee and the calf at its ends."""
    ramp, s = skin(w, h, rng)
    a = (np.arange(w) + 0.5) / w
    X, Y = np.meshgrid(np.abs(a - 0.5) * 4, (np.arange(h) + 0.5) / h)
    knee = np.hypot(X / 0.42, (Y - 0.43) / 0.055)
    s[knee < 0.85] += 0.8
    s[(np.abs(knee - 1) < 0.16) & (Y > 0.42)] = 2.4
    s[(X < 0.1) & (Y > 0.52) & (Y < 0.88)] += 1.0
    s[(np.abs(X - 0.4) < 0.05) & (Y > 0.1) & (Y < 0.34)] -= 0.9
    B = 2 - X
    s[(np.abs(Y - 0.44) < 0.011) & (B < 0.6)] = 2
    s[(B < 0.07) & (Y > 0.5) & (Y < 0.68)] -= 1.4
    return ramp, s


def toes(w, h, rng):
    """A foot from the toes back to the heel. The top of the foot is at the strip's ends."""
    ramp, s = skin(w, h, rng)
    a = (np.arange(w) + 0.5) / w
    top = np.minimum(a, 1 - a)
    for x in (0.045, 0.1, 0.155):
        s[: max(3, h // 4), np.abs(top - x) < 0.6 / w] = 1.8
    s[:, np.abs(top - 0.27) < 0.02] = 2.4
    return ramp, s


def stone_face(w, h, rng):
    """Round a head, with the face in the strip's middle."""
    ramp, s = skin(w, h, rng)
    a = (np.arange(w) + 0.5) / w
    X, Y = np.meshgrid(np.abs(a - 0.5) * 4, (np.arange(h) + 0.5) / h)
    s[(np.abs(X - 0.34) < 0.24) & (np.abs(Y - 0.3) < 0.035)] = 2.2            # brows
    s[(np.abs(X - 0.34) < 0.19) & (np.abs(Y - 0.41) < 0.045)] = 0.8           # eyes
    s[(np.abs(X - 0.4) < 0.2) & (np.abs(Y - 0.54) < 0.05)] = 6.0              # cheeks
    s[(X < 0.24) & (np.abs(Y - 0.75) < 0.03)] = 1.4                       # mouth
    s[(X < 0.18) & (np.abs(Y - 0.83) < 0.03)] = 6.0
    s[(np.abs(X - 0.75) < 0.05) & (Y > 0.6)] -= 1.2                         # jaw
    return ramp, s


def hat(w, h, rng):
    """A tall crown: upright flutes and a band round its foot."""
    k = np.arange(w) % 5
    s = 4.4 + np.where(k < 1, -1.6, np.where(k < 2, 1.2, 0))[None] + 0.5 * (R.noise(w, h, 6, rng) - 0.5)
    s = np.repeat(s, h, 0) if s.shape[0] == 1 else s
    s[:1] = 6.4
    return RED, s


def band(w, h, rng):
    s = np.full((h, w), 4.8)
    s[:1] = s[-1:] = 1.8
    s[1:3] = 6.2
    return RED, s


def figure(m, kilt, torso):
    """A standing man of carved stone, 2.45 m to the top of the head, feet on the floor. The arms and head are the caller's."""
    for s in (-1, 1):
        leg = [(1.22, 0.12, 0.13, 0.125, 0.0), (0.98, 0.118, 0.13, 0.14, 0.005), (0.78, 0.094, 0.105, 0.155, 0.012), (0.67, 0.083, 0.092, 0.16, 0.016),
               (0.6, 0.08, 0.086, 0.163, 0.004), (0.46, 0.088, 0.1, 0.168, -0.02), (0.3, 0.068, 0.076, 0.176, -0.02), (0.15, 0.052, 0.06, 0.182, -0.02), (0.04, 0.058, 0.07, 0.184, -0.02)]
        loft(m, [((s * x, y, z), (w, 0, 0), (0, 0, -d)) for y, w, d, x, z in leg], shin, 0, 10)
        foot = [(0.275, 0.062, 0.018, 0.018), (0.25, 0.084, 0.026, 0.012), (0.18, 0.086, 0.036, 0.008), (0.08, 0.07, 0.06, 0.0), (0.0, 0.06, 0.085, 0.0), (-0.07, 0.055, 0.06, 0.0), (-0.1, 0.035, 0.035, 0.0), (-0.108, 0.006, 0.03, 0.0)]
        loft(m, [((s * (0.186 + x), h, z), (w, 0, 0), (0, h, 0)) for z, w, h, x in foot], toes, 0, 10)
    loft(m, upright([(1.58, 0.185, 0.14, 0.0), (1.48, 0.225, 0.175, -0.004), (1.3, 0.262, 0.2, -0.004), (1.02, 0.285, 0.215, 0.0)]), kilt, 0, 20,
         (lambda t, a: 1 + 0.03 * t * math.cos(a * 10)), (True, True), None, (lambda t, a: (0.045 * math.sin(a * 5) + 0.03 * math.sin(a * 7)) * (t > 0.99)) if kilt is thatched else None)
    loft(m, upright([(1.6, 0.195, 0.152, 0.004), (1.57, 0.212, 0.168, 0.004), (1.48, 0.236, 0.186, 0.0), (1.455, 0.228, 0.178, 0.0)]), belt, 0, 16)
    loft(m, upright(torso), chest, 0, 16)


TORSO = [(2.2, 0.085, 0.085, 0.0), (2.14, 0.14, 0.1, 0.0), (2.08, 0.23, 0.13, -0.004), (1.98, 0.265, 0.168, 0.004), (1.87, 0.25, 0.172, 0.01), (1.74, 0.212, 0.146, 0.008), (1.62, 0.188, 0.132, 0.006), (1.54, 0.192, 0.14, 0.0)]


def spear_arm(m, top, foot):
    """The left arm holds a spear upright, away from the body."""
    hand = np.array((0.43, 1.79, 0.17))
    R_limb(m, [(0.235, 2.045, 0.0), (0.3, 1.99, -0.005), (0.355, 1.87, -0.02), (0.4, 1.7, -0.02)], [0.07, 0.092, 0.084, 0.064], skin, 9)
    R_limb(m, [(0.4, 1.7, -0.02), (0.425, 1.74, 0.08), hand - (0, 0, 0.03)], [0.066, 0.062, 0.045], skin, 9, 2)
    R.bar(m, (0.43, foot, 0.2), (0.43, top - 0.42, 0.2), 0.05, shaft, 1)
    loft(m, [((0.43, y, 0.2), (w, 0, 0), (0, 0, -d)) for y, w, d in ((top, 0.006, 0.005), (top - 0.2, 0.034, 0.018), (top - 0.34, 0.05, 0.022), (top - 0.4, 0.034, 0.03), (top - 0.46, 0.036, 0.036))], worn, 6, 6)
    loft(m, upright_at(0.43, [(1.86, 0.05, 0.05, 0.2), (1.845, 0.062, 0.062, 0.195), (1.75, 0.062, 0.062, 0.195), (1.735, 0.05, 0.05, 0.2)]), skin, 4, 8)
    for y in (1.835, 1.808, 1.781, 1.754):
        R.bar(m, (0.385, y, 0.262), (0.47, y, 0.25), 0.026, skin, 5)


def upright_at(x, rows):
    return [((x, y, z), (w, 0, 0), (0, 0, -d)) for y, w, d, z in rows]


def guards():
    """The tomb's guards: a tall crown split into two points, a hand on an upright spear, a kilt with a sash."""
    CLOTH = "4a2a22 66392d 82503f 9c644d b57a5f c98f72 dca888 ecc4a4"
    AMBER = "4f240f 6d3311 8a4414 a65819 c06f22 d38530 e59f45 f5bd68"
    for path, tall, ramp, cloth in (("tomb/guard_right", 3.0, SAND, CLOTH), ("tomb/gold_guard_right", 3.2, GILT, AMBER), ("tomb/gold_guard_left", 3.2, GILT, AMBER), ("tomb/guard_broken", 2.7, SAND, CLOTH)):
        m = prop(path, tall, False, "statues")
        tones[STONE], tones[RED] = ramp, cloth
        broken = path.endswith("broken")
        k, lift = (tall - (0 if broken else 0.14)) / (2.7 if broken else 2.87), 0 if broken else 0.14
        if not broken:
            box(m, (0.8, 0.08, 0.84), (0, 0, 0.05), worn)
            box(m, (0.8, 0.06, 0.84), (0, 0.08, 0.05), worn, taper=(0.94, 0.94))
        flip = path.endswith("left")
        m.place = (np.diag((-k if flip else k, k, k)).astype(float), np.array((0, lift, 0), float))
        torso = TORSO if not broken else TORSO[3:]
        figure(m, linen, torso)
        box(m, (0.13, 0.2, 0.05), (0, 1.36, 0.185), buckle)
        loft(m, [((0, 1.37, 0.2), (0.058, 0, 0), (0, 0, -0.016)), ((0, 1.1, 0.232), (0.066, 0, 0), (0, 0, -0.016)), ((0, 0.9, 0.236), (0.066, 0, 0), (0, 0, -0.016))], sash, 0, 4, size=(48, 30))
        for s in (-1, 1):
            R.bar(m, (s * 0.06, 1.43, 0.176), (s * 0.18, 1.53, 0.122), 0.055, belt, 3)
        spear_arm(m, 2.7, -lift / k)
        if broken:
            # The head, the neck and the other arm are gone. The break is rough and pale.
            rough = lambda t, a: 1 + 0.05 * math.sin(a * 5 + t * 9) * (t < 0.9)
            slope = lambda t, a: (0.11, 0.5, 0.85, 0.1)[round(t * 3)] * (0.1 * math.sin(a) + 0.025 * math.sin(a * 3 + 1))
            loft(m, upright([(2.1, 0.03, 0.03, 0.0), (2.09, 0.13, 0.09, 0.0), (2.04, 0.225, 0.135, 0.0), (1.93, 0.266, 0.176, 0.006)]), pale, 0, 14, rough, (True, False), None, slope)
            continue
        R_limb(m, [(-0.235, 2.045, 0.0), (-0.297, 1.99, 0.0), (-0.335, 1.86, -0.015), (-0.345, 1.66, -0.02)], [0.07, 0.092, 0.084, 0.066], skin, 9)
        R_limb(m, [(-0.345, 1.66, -0.02), (-0.342, 1.52, 0.01), (-0.33, 1.33, 0.05)], [0.068, 0.065, 0.045], skin, 9, 2)
        R_limb(m, [(-0.33, 1.33, 0.05), (-0.328, 1.24, 0.065), (-0.32, 1.14, 0.075)], [0.042, 0.052, 0.03], skin, 7, 3)
        loft(m, upright([(2.21, 0.1, 0.1, 0.0), (2.16, 0.145, 0.135, 0.005), (2.1, 0.185, 0.165, 0.012), (2.05, 0.15, 0.15, 0.03)]), scarf, 0, 14)
        loft(m, [((0, 2.1, 0.16), (0.12, 0, 0), (0, 0, -0.025)), ((0, 2.03, 0.186), (0.075, 0, 0), (0, 0, -0.02)), ((0, 1.97, 0.186), (0.012, 0, 0), (0, 0, -0.014))], scarf, 1, 6)
        loft(m, upright([(2.5, 0.1, 0.12, 0.01), (2.42, 0.114, 0.132, 0.015), (2.34, 0.112, 0.13, 0.02), (2.26, 0.094, 0.115, 0.03), (2.19, 0.06, 0.078, 0.045), (2.17, 0.035, 0.05, 0.05)]), stone_face, 0, 16, size=(56, 24))
        loft(m, [((0, 2.4, 0.148), (0.012, 0, 0), (0, 0, -0.012)), ((0, 2.33, 0.158), (0.02, 0, 0), (0, 0, -0.026)), ((0, 2.315, 0.148), (0.02, 0, 0), (0, 0, -0.012))], gloss, 0, 6)
        for s in (-1, 1):
            ball(m, (s * 0.116, 2.36, 0.005), 0.026, skin, 6, 1.5)
        loft(m, upright([(2.52, 0.128, 0.146, 0.005), (2.45, 0.126, 0.146, 0.01)]), band, 0, 16)
        # Two tall leaves with a slot between them, joined at the foot, and a small sun in the slot.
        loft(m, upright([(2.62, 0.12, 0.12, 0.0), (2.51, 0.122, 0.138, 0.005)]), hat, 0, 16)
        for s in (-1, 1):
            leaf = [(2.93, 0.05, 0.008, 0.012), (2.89, 0.062, 0.026, 0.045), (2.82, 0.074, 0.046, 0.085), (2.72, 0.08, 0.057, 0.12), (2.6, 0.078, 0.058, 0.138), (2.53, 0.07, 0.052, 0.138)]
            loft(m, [((s * x, y, 0.0), (w, 0, 0), (0, 0, -d)) for y, x, w, d in leaf], hat, 1, 10)
        ball(m, (0, 2.66, 0.085), 0.034, gloss, 8)
        R.bar(m, (0, 2.53, 0.14), (0, 2.63, 0.115), 0.03, gloss, 5)


def pale(w, h, rng):
    return STONE, R.mottle(w, h, 6.0, rng, 4)


def ringed(w, h, rng):
    """A horn: ridges across it, all the way along."""
    s = np.full((h, w), 4.6) + 0.5 * (R.noise(w, h, 5, rng) - 0.5)
    y = np.arange(h)[:, None] % 5
    s = s + np.where(y < 1, -2.6, np.where(y < 2.5, 1.2, 0))
    return STONE, s


def scarf_plain(w, h, rng):
    return STONE, scarf(w, h, rng)[1]


def ram_face(w, h, rng):
    """Wrapped round the muzzle from its tip to the brow. The top of the nose is in the middle of the strip's ends."""
    ramp, s = skin(w, h, rng)
    a = (np.arange(w) + 0.5) / w                       # 0 and 1 run along the top of the nose, 0.5 under the jaw
    top = np.minimum(a, 1 - a)[None]
    y = ((np.arange(h) + 0.5) / h)[:, None]
    s = s + np.where(top < 0.07, 1.1, 0)
    s = np.where((np.abs(top - 0.32) < 0.025) & (y < 0.6), 1.0, s)               # the mouth
    s = np.where((np.abs(top - 0.13) < 0.05) & (np.abs(y - 0.1) < 0.07), 0.4, s)     # nostrils
    s = np.where((np.abs(top - 0.17) < 0.085) & (np.abs(y - 0.79) < 0.09), 6.4, s)    # eyes
    s = np.where((np.abs(top - 0.17) < 0.055) & (np.abs(y - 0.79) < 0.055), 0.2, s)
    return ramp, s


def fleece(w, h, rng):
    """Tight round curls, each a dark ring with a light middle."""
    X, Y = np.meshgrid(np.arange(w) + 0.0, np.arange(h) + 0.0)
    row = np.floor(Y / 5)
    dx, dy = (X + (row % 2) * 3) % 6 - 2.5, Y % 5 - 2
    d = np.hypot(dx, dy * 1.1)
    s = np.where(d < 1.1, 6.0, np.where(d < 2.1, 5.0, 3.7))
    return STONE, s + 0.6 * (R.noise(w, h, 6, rng) - 0.5)


def rams():
    """A ram-headed swordsman: palms together before the chest, two swords crossed on the back."""
    for path, H, ground, tall, ramp in (("tomb/lion_guard", 197, 185, 2.9, SAND), ("tomb/lion_guard_dark", 186, 185, 2.8, BLACK)):
        m = prop(path, 2.9, False, "statues")
        tones[STONE] = ramp
        lift = 0.0
        if H == 197:
            lift = 0.14
            box(m, (0.8, 0.08, 0.84), (0, 0, 0.05), worn)
            box(m, (0.8, 0.06, 0.84), (0, 0.08, 0.05), worn, taper=(0.94, 0.94))
        m.place = (np.eye(3), np.array((0, lift, 0), float))
        figure(m, thatched, TORSO)
        loft(m, [((0, 1.56, 0.17), (0.11, 0, 0), (0, 0, -0.03)), ((0, 1.45, 0.195), (0.085, 0, 0), (0, 0, -0.03)), ((0, 1.38, 0.2), (0.035, 0, 0), (0, 0, -0.025))], buckle, 0, 8, size=(28, 14))
        for s in (-1, 1):
            shoulder, elbow, hand = (s * 0.3, 1.985, 0.005), (s * 0.375, 1.72, 0.09), (s * 0.04, 1.75, 0.3)
            R_limb(m, [(s * 0.235, 2.045, 0.0), shoulder, (s * 0.345, 1.87, 0.03), elbow], [0.07, 0.092, 0.084, 0.066], skin, 9)
            R_limb(m, [elbow, (s * 0.21, 1.715, 0.23), hand], [0.07, 0.066, 0.042], skin, 9, 2)
            R_limb(m, [hand, (s * 0.03, 1.85, 0.305), (s * 0.02, 1.98, 0.29)], [0.038, 0.036, 0.02], skin, 7, 3, 1.3)
            # A sword from this shoulder to the other hip.
            hilt, guard, tip = np.array((s * 0.44, 2.3, -0.2)), np.array((s * 0.32, 2.14, -0.235)), np.array((-s * 0.42, 1.24, -0.25 - 0.03 * s))
            R_limb(m, [hilt, guard], [0.032, 0.03], ringed, 6, 4)
            d = (tip - guard) / np.linalg.norm(tip - guard)
            wide = np.cross(d, (0, 0, 1))
            wide /= np.linalg.norm(wide)
            deep = np.array((0, 0, 0.018))
            loft(m, [(guard, wide * 0.04, deep), (guard + (tip - guard) * 0.55, wide * 0.055, deep), (guard + (tip - guard) * 0.82, wide * 0.085, deep), (tip, wide * 0.008, deep * 0.4)], worn, 6, 4)
            R.bar(m, guard - wide * 0.09, guard + wide * 0.09, 0.045, worn, 7)
        loft(m, upright([(2.3, 0.14, 0.14, -0.02), (2.23, 0.185, 0.175, -0.01), (2.15, 0.21, 0.19, 0.0), (2.08, 0.17, 0.16, 0.0)]), scarf_plain, 8, 14)
        # The head hangs from its middle: the skull in fleece, the long nose, ears, and horns that curl round them.
        back = frame(m, (0, 2.42, 0.0), pitch=16)
        loft(m, upright([(0.245, 0.012, 0.012, -0.02), (0.235, 0.06, 0.06, -0.02), (0.195, 0.125, 0.125, -0.02), (0.1, 0.165, 0.165, -0.02), (0.0, 0.165, 0.17, -0.02), (-0.12, 0.14, 0.15, -0.03), (-0.2, 0.12, 0.12, -0.03)]), fleece, 0, 14)
        nose = [(0.35, 0.05, 0.042, -0.07), (0.33, 0.08, 0.072, -0.065), (0.28, 0.09, 0.088, -0.045), (0.2, 0.1, 0.105, -0.005), (0.1, 0.128, 0.135, 0.035), (0.03, 0.135, 0.15, 0.045)]
        loft(m, [((0, y, z), (w, 0, 0), (0, h, 0)) for z, w, h, y in nose], ram_face, 0, 14)
        for s in (-1, 1):
            curl = []
            for i in range(15):
                t = i / 14
                a = math.radians(100 - 400 * t)
                r = 0.165 - 0.105 * t
                curl.append((s * (0.13 + 0.12 * math.sin(min(1, t * 1.6) * math.pi / 2) + 0.05 * t), 0.05 + r * math.sin(a) + 0.02, -0.045 - r * math.cos(a) * -1 * -1))
            R_limb(m, curl, [0.066 - 0.05 * (i / 14) ** 1.3 for i in range(15)], ringed, 9, 9)
            loft(m, [((s * 0.15, 0.0, 0.045), (0, 0, 0.03), (0, 0.03, 0)), ((s * 0.24, -0.015, 0.075), (0, 0, 0.012), (0, 0.048, 0)), ((s * 0.33, -0.05, 0.09), (0, 0, 0.005), (0, 0.008, 0))], skin, 10, 6)
        m.place = turn()


# ---- the cobra throne

def scales(w, h, rng):
    """Slanting rows of pointed scales."""
    X, Y = np.meshgrid(np.arange(w), np.arange(h))
    s = 4.6 + 0.6 * (R.noise(w, h, 9, rng) - 0.5)
    s = np.where(((X + Y) % 8 == 0) | ((X - Y) % 8 == 0), 3.0, s)
    return STONE, np.where(((X + Y) % 8 == 2) & ((X - Y) % 8 > 3), s + 1.0, s)


def belly(w, h, rng):
    """Round a cobra: scales behind (the strip's ends), a gold rim, and brown belly plates in front (its middle)."""
    ramp, s = scales(w, h, rng)
    a = np.abs((np.arange(w) + 0.5) / w - 0.5)[None]
    y = np.arange(h)[:, None] % 7
    s = np.where(a < 0.15, np.where(y < 1, 1.0, np.where(y < 3, 3.3, 2.5)), s)
    s = np.where((a >= 0.15) & (a < 0.2), 6.2, s)
    return ramp, np.where(np.abs(a - 0.21) < 0.012, 1.0, s)


def framed(s, edge=3):
    """A raised gold border round a panel."""
    h, w = s.shape
    for i, v in enumerate((1.4, 6.4, 5.0, 1.0)[:edge + 1]):
        s[i, i:w - i] = s[h - 1 - i, i:w - i] = v
        s[i:h - i, i] = s[i:h - i, w - 1 - i] = v
    return s


def throne_back(w, h, rng):
    """The outside of the throne's back: a border, a sun with rays, and wide wings of feathers under it."""
    X, Y = np.meshgrid((np.arange(w) + 0.5) - w / 2, (np.arange(h) + 0.5))
    s = R.mottle(w, h, 3.0, rng, 8)
    cx, cy = np.abs(X), Y - h * 0.3
    d, a = np.hypot(X, cy), np.arctan2(cy, X)
    s[(d > w * 0.2) & (d < w * 0.42) & (np.sin(a * 16) > 0)] = 4.6
    s[d < w * 0.19] = 6.2
    s[np.abs(d - w * 0.19) < 0.8] = 1.0
    wing = (Y > h * 0.56) & (Y < h * 0.9) & (cx > 1)
    s[wing] = 5.0
    s[wing & ((cx + (Y - h * 0.56) * 0.35).astype(int) % 5 == 0)] = 1.8
    s[wing & (((Y - h * 0.56 + cx * 0.3).astype(int)) % 10 == 0)] = 1.4
    return STONE, framed(s)


def throne_side(w, h, rng):
    """The side of the seat: three upright panels with a lozenge in each."""
    s = np.full((h, w), 2.6) + 0.5 * (R.noise(w, h, 6, rng) - 0.5)
    n = max(8, w // 3)
    x = np.arange(w) % n
    X, Y = np.meshgrid(np.abs(x - n / 2 + 0.5), np.abs(np.arange(h) - h / 2 + 0.5))
    d = X / (n * 0.36) + Y / (h * 0.34)
    s[d < 1] = 5.2
    s[np.abs(d - 1) < 0.14] = 1.0
    s[d < 0.4] = 6.8
    s[:, x == 0] = 1.0
    s[:, (x == 1) | (x == n - 1)] = 5.8
    return STONE, framed(s)


def plaque(w, h, rng):
    """The gable: a lattice of gold on brown."""
    X, Y = np.meshgrid(np.arange(w), np.arange(h))
    s = np.full((h, w), 2.4)
    s[((X + Y) % 10 < 2) | ((X - Y) % 10 < 2)] = 5.6
    s[((X + Y) % 10 == 2) | ((X - Y) % 10 == 2)] = 1.0
    return STONE, s


def arm_rest(w, h, rng):
    s = R.mottle(w, h, 5.4, rng, 6)
    s[:1] = s[-1:] = 1.6
    s[:, ::7] = 2.6
    return STONE, s


def gloss(w, h, rng):
    s = R.mottle(w, h, 5.0, rng, 8)
    return STONE, s


def maw(w, h, rng):
    return RED, np.full((h, w), 1.0)


def ruby(w, h, rng):
    s = np.full((h, w), 4.0)
    s[: max(1, h // 2), : max(1, w // 2)] = 6
    return RED, s


def cobra(m, at, yaw, pitch, size):
    """A cobra's head: flat and wide at the jaw, with a blunt nose, a half open mouth and red eyes. Its nose is forward."""
    back = frame(m, at, yaw, pitch)
    k = size
    upper = [(0.27, 0.05, 0.02, 0.0), (0.245, 0.078, 0.04, 0.006), (0.15, 0.115, 0.058, 0.02), (0.02, 0.17, 0.07, 0.035), (-0.08, 0.15, 0.066, 0.025), (-0.16, 0.085, 0.05, 0.0)]
    loft(m, [((0, y * k, z * k), (w * k, 0, 0), (0, h * k, 0)) for z, w, h, y in upper], gloss, 0, 12)
    lower = [(0.22, 0.045, 0.012, -0.075), (0.12, 0.09, 0.02, -0.07), (0.0, 0.135, 0.03, -0.045), (-0.08, 0.12, 0.03, -0.02)]
    loft(m, [((0, y * k, z * k), (w * k, 0, 0), (0, h * k, 0)) for z, w, h, y in lower], gloss, 1, 10)
    loft(m, [((0, -0.03 * k, 0.215 * k), (0.045 * k, 0, 0), (0, 0.02 * k, 0)), ((0, -0.025 * k, 0.0), (0.12 * k, 0, 0), (0, 0.035 * k, 0))], maw, 0, 8)
    for s in (-1, 1):
        ball(m, (s * 0.098 * k, 0.058 * k, 0.125 * k), 0.034 * k, ruby, 7)
        R.bar(m, (s * 0.055 * k, 0.066 * k, 0.17 * k), (s * 0.145 * k, 0.076 * k, 0.06 * k), 0.028 * k, gloss, 2)
        R.bar(m, (s * 0.034 * k, -0.02 * k, 0.232 * k), (s * 0.034 * k, -0.075 * k, 0.222 * k), 0.013 * k, tooth, 3)
    m.place = back


def tooth(w, h, rng):
    return STONE, np.full((h, w), 7.0)


def throne():
    path = "tomb/throne_snake"
    m = prop(path, 2.7, False, "statues")
    tones[STONE], tones[RED] = GILT, BLOOD
    seat = Cut(path, 32, 94, 58, 123)
    box(m, (0.78, 0.62, 0.8), (0, 0, 0.06), seat, throne_side, Cut(path, 34, 60, 55, 90), throne_side)
    box(m, (0.74, 1.3, 0.16), (0, 0.6, -0.3), Cut(path, 27, 48, 62, 90), arm_rest, gloss, throne_back)
    # The gable: two sloping gold beams over a lattice, with the red stone in the middle.
    m.quad((-0.12, 2.16, -0.24), (0.12, 2.16, -0.24), (0.4, 1.86, -0.24), (-0.4, 1.86, -0.24), plaque, 1, (0, 0, 1))
    m.quad((0.12, 2.16, -0.36), (-0.12, 2.16, -0.36), (-0.4, 1.86, -0.36), (0.4, 1.86, -0.36), plaque, 1, (0, 0, -1))
    R.bar(m, (-0.42, 1.88, -0.3), (0.42, 1.88, -0.3), 0.19, arm_rest, 1)
    R.bar(m, (-0.14, 2.17, -0.3), (0.14, 2.17, -0.3), 0.15, gloss, 1)
    for s in (-1, 1):
        R.bar(m, (s * 0.41, 1.88, -0.3), (s * 0.13, 2.18, -0.3), 0.16, gloss, 2)
    ball(m, (0, 2.04, -0.2), 0.085, ruby, 9)
    for s in (0, 1):
        F = (lambda b: (90 - b[2], b[1], 90 - b[0], b[3])) if s else (lambda b: b)
        k = 1 if s else -1
        x = 0.43 * k
        box(m, (0.17, 0.13, 0.84), (x, 0.78, 0.05), Cut(path, *F((17, 92, 30, 102))), arm_rest)
        for z in (0.4, -0.24):
            R_limb(m, [(x, 0.8, z), (x, 0.6, z)], [0.075, 0.07], arm_rest, 8, 4)
            puff(m, path, 0.0205, 1.0, box=F((16, 102, 28, 123)), mid=F((16, 0, 28, 0))[0] + 6, ground=123, at=(x, 0, z), step=5, sides=4)
        # The body climbs beside the throne, bows far out, narrows, spreads into a hood and bends its head to the hall.
        coil = [((0.34, 0.86, -0.42), 0.1, 0.1), ((0.55, 1.02, -0.4), 0.14, 0.12), ((0.68, 1.24, -0.36), 0.165, 0.125), ((0.68, 1.46, -0.34), 0.16, 0.115), ((0.57, 1.68, -0.34), 0.15, 0.1),
                ((0.5, 1.86, -0.34), 0.2, 0.08), ((0.53, 2.02, -0.32), 0.265, 0.066), ((0.6, 2.18, -0.27), 0.25, 0.064), ((0.65, 2.3, -0.2), 0.15, 0.07), ((0.66, 2.37, -0.13), 0.09, 0.07)]
        neck(m, [((p[0] * k, p[1], p[2]), w, d) for p, w, d in coil], k * 18)
        cobra(m, (0.67 * k, 2.4, -0.02), k * 18, 30, 1.4)
    neck(m, [((0, 1.7, -0.46), 0.1, 0.07), ((0, 1.98, -0.47), 0.16, 0.07), ((0, 2.2, -0.45), 0.27, 0.062), ((0, 2.38, -0.41), 0.26, 0.06), ((0, 2.52, -0.33), 0.15, 0.065), ((0, 2.58, -0.26), 0.09, 0.065)], 0)
    cobra(m, (0, 2.6, -0.15), 0, 30, 1.4)


def neck(m, rows, yaw):
    """A cobra's body and hood, from the foot up: (middle, half width, half depth), facing `yaw`."""
    a = math.radians(yaw)
    across, front = np.array((math.cos(a), 0, -math.sin(a))), np.array((math.sin(a), 0, math.cos(a)))
    loft(m, [(p, across * w, -front * d) for p, w, d in rows[::-1]], belly, 0, 14)


def build():
    lamp_bearers(), guards(), rams(), throne()
