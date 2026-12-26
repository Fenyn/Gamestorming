"""Reeds, ferns, palms, cacti, willows and the desert's rock spire."""
import math

import numpy as np

import draw_rooms as R
from room_cuts import Cut, patch, prop, sprite, tones, turn

LEAF, STEM, HEAD, TRUNK = R.RUBBLE, R.WOOD, R.CLAY, R.BARK
REED = "1e3a22 27482a 315a34 3c6b3e 4a7c49 5a8c57 6c9c67 80ad79"
CATTAIL = "33241f 45322a 573f35 6a4e42 7d6052 907163 a38577 b79a8c"
FERN = "16331f 1c4529 235834 2b6b40 337e4b 439158 58a469 73b87f"
PALM = "183620 214a28 2b5e30 377438 468843 579b4f 6cac5f 86bd74"
EARTH = "3f3120 54432c 69553a 7b6646 8c7752 9d8862 ae9a74 c1ad88"


def size(metres, steps=(4, 8, 14, 24, 40, 64, 96, 144, 224)):
    """Pixels for a length, in a few fixed steps, so limbs of nearly the same size share a patch."""
    want = metres * R.PPM
    return min(steps, key=lambda s: abs(math.log(s / max(1, want))))


def tube(m, points, radii, paint, sides=7, cap=False):
    """A bent limb through the points, thick as the radii, with the paint wrapped round it and laid along it."""
    P = [np.array(p, float) for p in points]
    along = [0.0]
    for a, b in zip(P, P[1:]):
        along.append(along[-1] + np.linalg.norm(b - a))
    spot = patch(paint, size(math.tau * max(radii)), size(along[-1]), 1)
    way = [P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)] for i in range(len(P))]
    way = [d / np.linalg.norm(d) for d in way]
    s = np.cross(way[0], (0, 0, 1) if abs(way[0][2]) < 0.9 else (1, 0, 0))
    rings = []
    for p, d, r in zip(P, way, radii):
        s = s - d * np.dot(s, d)
        s = s / np.linalg.norm(s)
        t = np.cross(d, s)
        rings.append([(p + (s * math.cos(k / sides * math.tau) + t * math.sin(k / sides * math.tau)) * r, s * math.cos(k / sides * math.tau) + t * math.sin(k / sides * math.tau)) for k in range(sides + 1)])
    top = along[-1]
    for i in range(len(P) - 1):
        for k in range(sides):
            q = [(i + 1, k), (i + 1, k + 1), (i, k + 1), (i, k)]
            v = [rings[a][b] for a, b in q]
            uv = [(b / sides, 1 - along[a] / top) for a, b in q]
            for f in ((0, 1, 2), (0, 2, 3)):
                m.tri([v[u][0] for u in f], [uv[u] for u in f], spot, [v[u][1] for u in f])
    if cap:
        tip = P[-1] + way[-1] * radii[-1] * 0.7
        for k in range(sides):
            a, b = rings[-1][k], rings[-1][k + 1]
            m.tri([tip, b[0], a[0]], [(0.5, 0.0), ((k + 1) / sides, 0.04), (k / sides, 0.04)], spot, [way[-1], b[1] + way[-1], a[1] + way[-1]])


def leaf(m, spine, wide, paint, fold=0.25, seed=0, lift=0.0):
    """A leaf along the spine: two strips that meet in a fold. Lit from above from either side."""
    S = [np.array(p, float) for p in spine]
    long = [0.0]
    for a, b in zip(S, S[1:]):
        long.append(long[-1] + np.linalg.norm(b - a))
    spot = patch(paint, size(max(wide) * 2), size(long[-1]), seed)
    edges = []
    for i, p in enumerate(S):
        d = S[min(i + 1, len(S) - 1)] - S[max(i - 1, 0)]
        side = np.cross(d, (0, 1, 0))
        if np.linalg.norm(side) < 1e-4:
            side = np.cross(d, (1, 0, 0.3))
        side = side / np.linalg.norm(side)
        up = np.cross(side, d / np.linalg.norm(d))
        edges.append((p + side * wide[i] - up * wide[i] * fold, p, p - side * wide[i] - up * wide[i] * fold, up, side))
    for i in range(len(S) - 1):
        a, b = edges[i], edges[i + 1]
        v0, v1 = long[i] / long[-1], long[i + 1] / long[-1]
        for j, (u0, u1) in enumerate(((0, 0.5), (0.5, 1))):
            n = a[3] + (a[4] if j == 0 else -a[4]) * 0.35 + np.array((0, 0.6 + lift, 0))
            for t in (((a[j], u0, v0), (a[j + 1], u1, v0), (b[j + 1], u1, v1)), ((a[j], u0, v0), (b[j + 1], u1, v1), (b[j], u0, v1))):
                if min(np.linalg.norm(t[q][0] - t[(q + 1) % 3][0]) for q in range(3)) > 1e-5:
                    m.tri([q[0] for q in t], [q[1:] for q in t], spot, [n] * 3)


def grass(w, h, rng):
    """One narrow blade: pale along the middle, dark at the foot."""
    s = np.full((h, w), 3.6) + np.linspace(-2.2, 1.6, h)[:, None]
    s[:, w // 2:] += 0.9
    return LEAF, s


def cattail(w, h, rng):
    s = np.full((h, w), 3.6) + rng.choice([-0.6, 0, 0.8], (h, w))
    s[:, : max(1, w // 3)] += 1.3
    return HEAD, s


def frond(w, h, rng):
    """A palm frond from stalk to tip: a pale rib, leaflets slanting off it, and slits in the edge."""
    X, Y = np.meshgrid(np.abs((np.arange(w) + 0.5) / w * 2 - 1), np.arange(h, dtype=float))
    s = np.full((h, w), 4.0) + 0.5 * (np.arange(w) < w / 2)[None]
    slant = (Y - X * w * 0.32) % 8
    s[slant < 1] -= 1.7
    s[(slant >= 1) & (slant < 2.2)] += 1.1
    s[X < 0.1] = 6
    s[(X > 0.72) & (slant < 2.6)] = R.CLEAR
    s[X > 0.93] = np.minimum(s[X > 0.93], 2.2)
    s += np.linspace(-0.9, 0.7, h)[:, None]
    return LEAF, s


def reed(m, x, z, tall, lean, spin, tail=True):
    top = np.array((x + math.sin(spin) * lean, tall, z + math.cos(spin) * lean))
    foot = np.array((x, -0.02, z))
    body = foot + (top - foot) * 0.68
    tube(m, [foot, body], [0.011, 0.009], grass, 3)
    if tail:
        tube(m, [body, top], [0.021, 0.017], cattail, 4, cap=True)
    for k in range(2):
        a = spin + 1.2 + k * 2.6
        L = 0.14 + 0.05 * k
        leaf(m, [foot, foot + (math.sin(a) * L * 0.5, L * 0.75, math.cos(a) * L * 0.5), foot + (math.sin(a) * L, L * 0.8, math.cos(a) * L)], [0.012, 0.02, 0.001], grass, 0.1)


def sword(m, x, z, tall, lean, spin, wide=0.016):
    s, c = math.sin(spin), math.cos(spin)
    leaf(m, [(x, -0.02, z), (x + s * lean * 0.3, tall * 0.55, z + c * lean * 0.3), (x + s * lean, tall, z + c * lean)], [wide, wide * 0.9, 0.001], grass, 0.1)


def reeds():
    rng = np.random.default_rng(3)
    for path, tall, tips, spread, blades in (("swamp/reed", 0.55, 1, 0, 0), ("swamp/reeds_a", 0.85, 5, 0.24, 2), ("swamp/reeds_b", 0.8, 3, 0.17, 1),
                                             ("swamp/reed_bed", 0.95, 11, 0.34, 8), ("swamp/reed_wall", 1.4, 9, 0.42, 54)):
        m = prop(path, tall, True, "swamp")
        tones[LEAF], tones[HEAD] = REED, CATTAIL
        for k in range(tips):
            a, r = k * 2.4 + rng.uniform(-0.3, 0.3), spread * math.sqrt((k + 0.4) / tips) if tips > 1 else 0
            reed(m, math.sin(a) * r, math.cos(a) * r, tall * rng.uniform(0.68, 0.97), rng.uniform(0.0, 0.09), rng.uniform(0, 6.3))
        for k in range(blades):
            a, r = k * 2.4 + 1, spread * 1.1 * math.sqrt((k + 0.5) / blades)
            sword(m, math.sin(a) * r, math.cos(a) * r, tall * rng.uniform(0.55, 0.98), rng.uniform(0.03, 0.2), rng.uniform(0, 6.3), 0.032 if tall > 1 else 0.015)


def ferns():
    for path, tall, count, L in (("swamp/fern_a", 0.42, 18, 0.34), ("swamp/fern_b", 0.38, 15, 0.31), ("swamp/sprout", 0.18, 8, 0.15)):
        m = prop(path, tall, True, "swamp")
        tones[LEAF] = FERN
        rng = np.random.default_rng(count)
        for k in range(count):
            a, up = k * 2.399, 0.15 + 1.15 * k / count
            d = np.array((math.sin(a) * math.cos(up), math.sin(up), math.cos(a) * math.cos(up)))
            long = L * rng.uniform(0.85, 1.1)
            tip = d * long - np.array((0, long * 0.22 * math.cos(up), 0))
            leaf(m, [d * 0.02, d * long * 0.55 + (0, long * 0.08, 0), np.maximum(tip, (-9, 0.01, -9))], [L * 0.07, L * 0.1, 0.001], grass, 0.3)


def crown(m, at, spin, size, seed):
    rng = np.random.default_rng(seed)
    at = np.array(at, float)
    for k in range(11):
        a = spin + k * math.tau / 11 * 1.0 + rng.uniform(-0.12, 0.12)
        high = 0.55 if k % 2 else 0.16
        L = size * rng.uniform(0.9, 1.08)
        d = np.array((math.sin(a), 0, math.cos(a)))
        spine = []
        for t in (0, 0.2, 0.45, 0.7, 1.0):
            spine.append(at + d * L * (t - 0.16 * t * t * (1.6 - high)) + np.array((0, L * (high * 1.5 * t - (0.72 + high * 0.72) * t * t), 0)))
        leaf(m, spine, [0.04 * size, 0.18 * size, 0.23 * size, 0.18 * size, 0.01], frond, 0.42, k % 2)
    tones[HEAD] = CATTAIL
    for k in range(4):
        a = k * 1.6 + spin
        R_ball(m, at + (math.sin(a) * 0.09, -0.08, math.cos(a) * 0.09), 0.07)


def R_ball(m, at, r):
    from room_cuts import ball
    ball(m, at, r, cattail, 6)


def palms():
    skin = Cut("trees/desert_palm_b", 58, 100, 78, 200, wrap=True, fit=True)

    def trunk(m, foot, top, bow, r):
        foot, top = np.array(foot, float), np.array(top, float)
        pts = []
        for i in range(7):
            t = i / 6
            pts.append(foot + (top - foot) * t + np.array(bow) * math.sin(t * math.tau) * -0.5)
        tube(m, pts, [r * 1.18, r * 1.02, r, r * 0.95, r * 0.9, r * 0.82, r * 0.7], skin, 8)
    for path, tall, stems in (("trees/desert_palm_a", 215 / 48, [((0.1, -0.05, 0), (-0.85, 3.5, 0.1), (0.5, 0, 0.1), 3)]),
                              ("trees/desert_palm_b", 226 / 48, [((0, -0.05, 0), (-0.08, 3.75, 0), (0.06, 0, 0.1), 5)]),
                              ("trees/desert_palm_pair", 243 / 48, [((0.14, -0.05, 0.16), (-0.75, 3.35, 0.45), (0.45, 0, 0.1), 7), ((-0.16, -0.05, -0.16), (0.15, 4.05, -0.5), (0.1, 0, -0.12), 9)])):
        m = prop(path, tall, True, "plants")
        tones[LEAF] = PALM
        for foot, top, bow, seed in stems:
            trunk(m, foot, top, bow, 0.2)
            crown(m, np.array(top) + (0, 0.02, 0), seed, 1.6, seed)


def cacti():
    for path, tall, arms in (("trees/desert_cactus_a", 68 / 48, [(0.55, 0.3, 1.0, -1), (0.72, 0.24, 1.1, 1)]),
                             ("trees/desert_cactus_b", 84 / 48, [(0.72, 0.3, 1.42, -1), (0.5, 0.27, 0.98, 1), (0.95, 0.24, 1.5, 0.2)])):
        m = prop(path, tall, True, "plants")
        skin = Cut("trees/desert_cactus_b", 14, 30, 22, 76, wrap=True, fit=True)
        r = 0.125
        ribbed(m, [(0, -0.03, 0), (0.01, tall * 0.5, 0), (0, tall - 0.08, 0)], [r, r * 1.05, r * 0.86], skin)
        for y, out, top, side in arms:
            a = side * 1.5
            d = np.array((math.sin(a), 0, math.cos(a) * 0.8))
            ribbed(m, [d * 0.06 + (0, y - 0.03, 0), d * out * 0.75 + (0, y - 0.01, 0), d * out + (0, y + 0.1, 0), d * out + (0, top - 0.05, 0)], [0.07, 0.08, 0.085, 0.072], skin, 8)
    m = prop("trees/desert_cactus_c", 83 / 48, True, "plants")
    skin = Cut("trees/desert_cactus_c", 13, 44, 25, 80, wrap=True, fit=True)
    ribbed(m, [(0, -0.03, 0), (0, 0.4, 0), (0.02, 0.72, 0)], [0.13, 0.15, 0.12], skin, 8)
    # x, y, z of the foot, lean, turn, height, width
    for x, y, z, lean, yaw, h, w in ((-0.02, 0.66, 0.0, -14, 15, 0.42, 0.13), (0.1, 0.58, 0.02, 38, -20, 0.46, 0.13), (-0.1, 0.52, 0.03, -48, 20, 0.36, 0.12), (0.02, 0.6, -0.06, 20, 80, 0.36, 0.12),
                                     (-0.12, 1.02, 0.02, -26, -10, 0.4, 0.12), (-0.06, 1.06, 0.0, 14, 40, 0.5, 0.115), (0.34, 0.94, 0.02, 24, 0, 0.36, 0.11), (0.34, 0.92, 0.04, 62, 30, 0.26, 0.09), (-0.34, 0.76, 0.05, -20, 30, 0.34, 0.1), (0.08, 0.92, -0.12, -10, 90, 0.36, 0.11)):
        m.place = turn(yaw, 0, -lean, (x, y, z))
        m.lathe([(h, 0.01, 0.008, 0), (h * 0.95, w * 0.5, 0.025, 0), (h * 0.7, w * 0.98, 0.045, 0), (h * 0.4, w * 0.9, 0.045, 0), (h * 0.1, w * 0.5, 0.035, 0), (0, w * 0.3, 0.025, 0)], 8, skin, 1)
    m.place = turn()


def ribbed(m, pts, radii, skin, sides=9):
    tube(m, pts, radii, skin, sides, cap=True)


class Mop(Cut):
    """A clump of hanging leaves. Each row is drawn out to the clump's full width, so the picture closes round a dome."""

    def key(self, w, h):
        return ("mop", self.path, self.box)

    def image(self, w, h):
        x0, y0, x1, y1 = self.box
        src = sprite(self.path)[y0:y1, x0:x1].copy()
        green = (src[..., 3] > 127) & (src[..., 1].astype(int) > src[..., 0].astype(int) + 8)
        out = np.zeros((y1 - y0, x1 - x0, 4), np.uint8)
        n = x1 - x0
        for y in range(y1 - y0):
            on = np.flatnonzero(green[y])
            if len(on) < 3:
                continue
            share = (y / (y1 - y0))
            lo, hi = on[0], on[-1] + 1
            if share < 0.45:
                take = on[np.minimum((np.arange(n) * len(on) / n).astype(int), len(on) - 1)]
                out[y] = src[y, take]
            else:
                out[y] = src[y]
                out[y][~green[y]] = 0
            out[y, :, 3] = np.where(out[y, :, 3] > 127, 255, 0)
        return np.concatenate((out, out[:, ::-1]), 1)


def mop(m, at, r, drop, piece, spin):
    """Leaves that hang from a round head: a dome, then a loose curtain."""
    m.place = turn(math.degrees(spin), at=at)
    m.lathe([(0.0, 0.02), (-0.05 * r / 0.5, r * 0.5), (-0.3 * r, r * 0.88), (-0.75 * r, r * 1.02), (-drop, r * 0.86)], 11, Mop("trees/swamp_willow", *piece), 1)
    m.place = turn()


CLUMPS = [(132, 0, 187, 114), (45, 2, 101, 88), (0, 53, 55, 152)]


def willows():
    bark = Cut("trees/swamp_willow_old", 104, 190, 140, 240, wrap=True, fit=True)

    def roots(m, r, count, reach):
        for k in range(count):
            a = k / count * math.tau + 0.35 * math.sin(k * 3)
            d = np.array((math.sin(a), 0, math.cos(a)))
            L = reach * (0.85 + 0.3 * math.sin(k * 5))
            tube(m, [d * r * 0.5 + (0, r * 1.5, 0), d * r * 1.25 + (0, r * 0.45, 0), d * L + (0, -0.05, 0)], [r * 0.42, r * 0.36, r * 0.12], bark, 5)
    m = prop("trees/swamp_willow", 5.0, True, "plants")
    tube(m, [(0, -0.05, 0), (-0.05, 0.7, 0), (-0.2, 1.5, 0), (-0.45, 2.3, 0.02)], [0.36, 0.27, 0.25, 0.21], bark, 9)
    roots(m, 0.3, 7, 0.75)
    for pts, r in (([(-0.45, 2.25, 0), (-0.75, 3.1, -0.1), (-0.65, 4.0, -0.25)], (0.19, 0.14, 0.08)), ([(-0.4, 2.2, 0), (-1.0, 2.75, 0.3), (-1.4, 3.2, 0.45)], (0.17, 0.12, 0.07)),
                   ([(-0.3, 2.0, 0), (0.45, 3.0, -0.3), (0.85, 4.1, -0.4)], (0.17, 0.12, 0.07)), ([(-0.3, 1.9, 0), (0.2, 2.6, 0.5), (0.35, 3.1, 0.75)], (0.15, 0.11, 0.07))):
        tube(m, pts, r, bark, 6)
    for at, r, drop, k in (((-0.65, 4.55, -0.25), 0.72, 1.75, 1), ((-1.4, 3.65, 0.45), 0.68, 2.0, 2), ((0.88, 4.7, -0.4), 0.72, 2.3, 0), ((0.38, 3.6, 0.8), 0.7, 1.75, 1), ((0.1, 4.3, -1.0), 0.66, 2.0, 0)):
        mop(m, at, r, drop, CLUMPS[k], k * 2.1 + r)
    m = prop("trees/swamp_willow_old", 305 / 48, True, "plants")
    tube(m, [(0.35, -0.05, 0), (0.3, 0.8, 0), (0.05, 1.8, 0), (-0.25, 2.9, 0)], [0.66, 0.47, 0.42, 0.36], bark, 10)
    m.place = turn(at=(0.35, 0, 0))
    roots(m, 0.52, 9, 1.2)
    m.place = turn()
    rng = np.random.default_rng(8)
    heads = [((-0.2, 6.3, 0.0), 0.95, 1.9)]
    heads += [((math.sin(a) * 1.15, 5.75 + 0.15 * math.sin(a * 3), math.cos(a) * 1.0), 0.85, 2.1) for a in (0.3, 1.6, 2.8, 4.0, 5.2)]
    heads += [((math.sin(a) * 1.75, 4.95 + 0.25 * math.sin(a * 2), math.cos(a) * 1.45), 0.78, 1.75) for a in np.arange(8) / 8 * math.tau]
    for i, (at, r, drop) in enumerate(heads):
        mop(m, (at[0] - 0.1, at[1], at[2]), r, drop * rng.uniform(0.9, 1.1), CLUMPS[i % 3], i * 1.7)
    for i in (1, 3, 5, 7, 9, 11):
        at = np.array(heads[i][0])
        start = np.array((-0.25, 2.8, 0))
        tube(m, [start, start + (at - start) * (0.5, 0.45, 0.5), at - (0.1, 0.35, 0)], [0.24, 0.16, 0.07], bark, 6)
    # The hollow, broken trunk.
    m = prop("trees/swamp_broken", 112 / 48, True, "plants")
    skin = Cut("trees/swamp_broken", 24, 48, 44, 78, wrap=True, fit=True)
    tube(m, [(0, -0.04, 0), (0.0, 0.5, 0), (0.1, 1.15, 0), (0.25, 1.6, 0)], [0.32, 0.21, 0.2, 0.19], skin, 8)
    m.place = turn(roll=-18, at=(0.25, 1.6, 0))
    for k, high in enumerate((0.62, 0.2, 0.34, 0.1, 0.3, 0.7, 0.45, 0.15)):
        a, b = k / 8 * math.tau, (k + 1) / 8 * math.tau
        at = lambda t, y, q: (math.sin(t) * q, y, math.cos(t) * q)
        m.quad(at(a, high, 0.17), at(b, high * 0.5, 0.18), at(b, -0.05, 0.19), at(a, -0.05, 0.19), skin, 0, at((a + b) / 2, 0.2, 1))
    m.disc(-0.02, 0.18, 8, R.dark, 1)
    m.place = turn()
    tube(m, [(0.2, 1.5, 0), (-0.2, 1.85, 0.1), (-0.62, 1.95, 0.15)], [0.12, 0.085, 0.04], skin, 6)
    for k in range(6):
        a = k / 6 * math.tau + 0.3
        d = np.array((math.sin(a), 0, math.cos(a)))
        tube(m, [d * 0.16 + (0, 0.36, 0), d * 0.38 + (0, 0.13, 0), d * 0.6 + (0, -0.05, 0)], [0.12, 0.09, 0.035], skin, 5)
    tones[LEAF] = REED
    for x, y, z, L in ((-0.35, 1.92, 0.12, 0.75), (-0.05, 1.8, 0.07, 0.5), (0.44, 1.75, 0.06, 0.9)):
        leaf(m, [(x, y, z), (x + 0.02, y - L * 0.5, z + 0.03), (x, y - L, z)], [0.012, 0.016, 0.008], grass, 0.1)


def spire():
    """A tall stack of split rock with rubble at its foot."""
    m = prop("trees/desert_spire", 195 / 48, True, "plants")
    tones[R.RUBBLE] = EARTH
    rng = np.random.default_rng(4)
    k = 0
    for y, r, count, wide, tall in ((-0.05, 0.42, 5, 0.66, 2.2), (0.9, 0.27, 4, 0.62, 2.0), (2.0, 0.14, 3, 0.56, 1.75), (0.0, 0.0, 1, 0.8, 3.3)):
        for i in range(count):
            a = i / count * math.tau + y * 1.4
            h = tall * rng.uniform(0.8, 1.08)
            w = wide * rng.uniform(0.85, 1.15)
            slab(m, (math.sin(a) * r, y, math.cos(a) * r), a, w, h, 300 + k)
            k += 1
    for y, ring, count, size in ((-0.05, 0.72, 9, 0.46), (0.28, 0.6, 7, 0.4), (0.72, 0.54, 4, 0.34)):
        for i in range(count):
            a = i / count * math.tau + ring * 5
            R.lump(m, (math.sin(a) * ring, y, math.cos(a) * ring), size * rng.uniform(0.85, 1.15), 340 + k)
            k += 1
    m.place = turn()


def slab(m, at, spin, w, h, seed):
    """An upright block of split rock that narrows and slants at the top."""
    rng = np.random.default_rng(seed)
    m.place = turn(math.degrees(spin) + rng.uniform(-14, 14), rng.uniform(-3, 5), rng.uniform(-3, 3), at)
    d = w * 0.8
    lo = [np.array(q) for q in ((-w / 2, 0, d / 2), (w / 2, 0, d / 2), (w / 2, 0, -d / 2), (-w / 2, 0, -d / 2))]
    hi = [q * rng.uniform(0.42, 0.7) + np.array((0, h * rng.uniform(0.78, 1.06), 0)) for q in lo]
    mid = np.array((0, h / 2, 0))
    for i in range(4):
        j = (i + 1) % 4
        spot, n = patch(strata, 32, 144 if h > 1.9 else 96, i % 3), R.outward(hi[i], hi[j], lo[j], mid)
        m.tri((hi[i], hi[j], lo[j]), ((0, 0), (1, 0), (1, 1)), spot, [n] * 3)
        m.tri((hi[i], lo[j], lo[i]), ((0, 0), (1, 1), (0, 1)), spot, [n] * 3)
    spot = patch(R.chunk, 20, 16, 0)
    m.tri((hi[3], hi[2], hi[1]), ((0, 0), (1, 0), (1, 1)), spot, [(0, 1, 0)] * 3)
    m.tri((hi[3], hi[1], hi[0]), ((0, 0), (1, 1), (0, 1)), spot, [(0, 1, 0)] * 3)


def strata(w, h, rng):
    """Rock split into upright flakes."""
    s = R.mottle(w, h, 4, rng, 6)
    x = int(rng.integers(3, 8))
    while x < w - 2:
        x = min(x, w - 2)
        a = int(rng.integers(0, max(1, h // 2)))
        b = int(rng.integers(h // 2, h))
        s[a:b, x] = 1
        s[a:b, min(w - 1, x + 1)] += 1.2
        x += int(rng.integers(5, 11))
    for k in range(max(1, h // 40)):            # a short ledge here and there
        y, a = int(rng.integers(4, h - 4)), int(rng.integers(0, w // 2))
        s[y, a:a + w // 3] = 1.8
        s[y + 1, a:a + w // 3] += 1.2
    s += np.linspace(1.1, -1.1, h)[:, None]
    s[:2] += 1.4
    return R.RUBBLE, s


def build():
    reeds(), ferns(), palms(), cacti(), willows(), spire()
