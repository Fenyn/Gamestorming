"""Cuts the title's Aveline from the measures in statue_look.py. She faces +Z and stands on a plinth 0.32 high."""
import math
import random

from mathutils import Vector

from statue_stone import Block, at, pleats

HEAD = Vector((0.0, 1.432, 0.052))
BOW = 0.17
SUN = Vector((0.0, 1.44, -0.150))
DISC = 0.215


def oval(y, x, z, n=8, turn=22.5):
    return [(x * math.sin(math.radians(turn + 360 / n * i)), y, z * math.cos(math.radians(turn + 360 / n * i))) for i in range(n)]


def gown(s):
    b, rng = Block(), random.Random(11)
    around = pleats(s["first"], s["first"] + 360, s["folds"], rng, s["uneven"])
    rings = []
    for y in s["gown_y"]:
        ring = []
        for a, ridge, share in around:
            t = math.radians(a)
            d = 0.0 if ridge else at(s["gown_deep"], y) * share
            ring.append(((at(s["gown_x"], y) - d) * math.sin(t), y, (at(s["gown_z"], y) - d) * math.cos(t)))
        rings.append(ring)
    b.skin(rings)
    wide = at(s["gown_x"], 0.965)
    b.skin([oval(0.965, wide + 0.002, 0.102), oval(1.07, 0.134, 0.124), oval(1.17, 0.145, 0.126), oval(1.245, 0.105, 0.098), oval(1.275, 0.060, 0.070)], caps=(False, True))
    for m in (-1, 1):
        low = [(-1, 0.15), (1, 0.15), (1, 0.215), (0.35, 0.240), (-0.35, 0.240), (-1, 0.215)]
        b.skin([[(m * 0.062 + x * 0.034, 0.32, z) for x, z in low], [(m * 0.062 + x * 0.027, 0.352 if z < 0.2 else 0.343 if z < 0.23 else 0.335, z - 0.006) for x, z in low]], caps=(False, True))
    return b


def cord(s):
    b = Block()
    wide = at(s["gown_x"], 0.965) + 0.014
    b.skin([oval(0.950, wide, 0.118), oval(0.984, wide, 0.122)], caps=(True, True))
    k = s["knot"]
    b.limb([(0, 0.992, 0.118), (0, 0.944, 0.122)], [(k, 0.014)] * 2, across=(1, 0, 0))
    for x0, x1, y1 in s["cord"]:
        out = lambda y: at(s["gown_z"], y) + 0.006
        r = k * 0.55
        b.limb([(x0, 0.945, 0.120), (x1, y1, out(y1))], [(r, 0.010)] * 2, across=(1, 0, 0))
        b.limb([(x1, y1, out(y1)), (x1, y1 - 0.046, out(y1 - 0.046) + 0.002)], [(r * 1.2, 0.013), (r * 2.0, 0.016)], across=(1, 0, 0))
    return b


def drape(levels, edge, rx, rz, deep, folds, hem, thick, band, uneven):
    """Cloth that hangs open in front, both halves, and its dark lining. edge(k, side): how far from the middle it opens at level k."""
    b, lining = Block(), Block()
    for m in (-1, 1):
        rng = random.Random(5 + m)
        around = pleats(0, 1, folds, rng, uneven)[1:]
        outer, inner = [], []
        for k, y in enumerate(levels):
            x, z = at(rx, y), at(rz, y)
            w = min(max(edge(k, m), 0.0), x * 0.98)
            first = math.degrees(math.asin(w / x))
            brim = math.degrees(math.asin(min(0.99, (w + band) / x)))
            row = [((x + 0.008) * math.sin(math.radians(a)), y, (z + 0.008) * math.cos(math.radians(a))) for a in (first, brim)]
            for q, ridge, share in around:
                t = math.radians(brim + 4 + (180 - brim - 4) * q)
                d = 0.0 if ridge else at(deep, y) * share
                drop = hem * (1 if ridge else -0.4) if k == 0 else 0.0
                row.append(((x - d) * math.sin(t), y - drop, (z - d) * math.cos(t)))
            row.append((0.0, y, -z))
            outer.append([(p[0] * m, p[1], p[2]) for p in row])
            inner.append([(p[0] * m * (1 - thick / math.hypot(p[0], p[2])), p[1], p[2] * (1 - thick / math.hypot(p[0], p[2]))) for p in row])
        for a, c, ia, ic in zip(outer, outer[1:], inner, inner[1:]):
            for i in range(len(a) - 1):
                mid = (Vector(a[i]) + Vector(c[i + 1])) / 2
                out = Vector((mid.x, 0.02, mid.z))
                b.quad(a[i], a[i + 1], c[i + 1], c[i], out)
                # Only the front of the lining can ever be seen.
                if i < 4:
                    lining.quad(ia[i], ia[i + 1], ic[i + 1], ic[i], -out)
            b.quad(a[0], c[0], ic[0], ia[0], (-m, 0, 0.3))
        for i in range(len(outer[0]) - 1):
            b.quad(outer[0][i], outer[0][i + 1], inner[0][i + 1], inner[0][i], (0, -1, 0))
    return b, lining


def mantle(s):
    edge = lambda k, m: at(s["mantle_open"], s["mantle_y"][k]) + s["zig"][k] * m
    return drape(s["mantle_y"], edge, s["mantle_x"], s["mantle_z"], s["mantle_deep"], s["mantle_folds"], s["mantle_hem"], 0.020, 0.022, s["uneven"])


def veil(s):
    b, lining = drape(s["veil_y"], lambda k, m: at(s["veil_gap"], s["veil_y"][k]), s["veil_x"], s["veil_z"], s["veil_deep"], s["veil_folds"], s["veil_hem"], 0.018, 0.020, s["uneven"])
    top, n = s["veil_y"][-1], s["crown"]
    x, z = s["veil_x"][-1][1], s["veil_z"][-1][1]
    b.skin([oval(top - 0.008, x + 0.008, z + 0.008, n, 0), oval(top + 0.024, x * 0.72, z * 0.70, n, 0), oval(top + 0.036, x * 0.3, z * 0.3, n, 0)], caps=(False, True))
    b.limb([(0, 1.22, -0.115), (0, 0.46, -0.185)], [(0.150, 0.030)] * 2, across=(1, 0, 0))
    return b, lining


def sleeves(s):
    b, lining = Block(), Block()
    rows = s["sleeve"]
    shape = {8: [(0.0, 1.0), (0.75, 0.62), (1.0, 0.0), (0.72, -0.55), (0.12, -1.0), (-0.60, -0.62), (-1.0, 0.0), (-0.75, 0.62)],
             6: [(0.45, 1.0), (1.0, 0.1), (0.62, -0.62), (0.0, -1.0), (-0.85, -0.45), (-0.8, 0.75)]}[s["sleeve_sides"]]
    for m in (-1, 1):
        rings = []
        for k, (c, w, up, down) in enumerate(rows):
            p, q = Vector(rows[max(k - 1, 0)][0]), Vector(rows[min(k + 1, len(rows) - 1)][0])
            along = Vector((q.x - p.x, 0, q.z - p.z)).normalized() if k > 1 or len(rows) < 4 and k else Vector((0.35, 0, 0.94))
            side = Vector((along.z, 0, -along.x))
            rings.append([Vector(c) + side * (w * x) + Vector((0, (up if y > 0 else down) * y, 0)) for x, y in shape])
        flip = lambda ring: [(p.x * m, p.y, p.z) for p in ring]
        b.skin([flip(r) for r in rings], caps=(True, False))
        # The open cuff: its thick lip, then the dark inside.
        end = rings[-1]
        mid = sum(end, Vector()) / len(end)
        lip = [mid + (p - mid) * 0.76 for p in end]
        deep = [mid + (p - mid) * 0.55 + Vector((0.050, 0.0, -0.060)) for p in end]
        for i in range(len(end)):
            j = (i + 1) % len(end)
            b.quad(*(flip([end[i], end[j], lip[j], lip[i]])), (-m * 0.5, 0, 1))
        lining.skin([flip(lip), flip(deep)], inward=True)
        lining.face(flip(deep), (-m * 0.5, 0, 1))
    return b, lining


def hands():
    """Two hands cupped side by side, tilted to the front: the little fingers meet lowest in the middle, the thumbs lie on the outer rims.
    Gives the palms and the fingers apart, since they are painted differently."""
    b, fingers = Block(), Block()
    for m in (-1, 1):
        q = lambda x, y, z: Vector((x * m, y, z))
        rim = [q(0.001, 1.080, 0.264), q(0.046, 1.100, 0.246), q(0.090, 1.082, 0.262), q(0.090, 1.046, 0.290), q(0.044, 1.016, 0.306), q(0.001, 1.000, 0.310)]
        hollow = q(0.044, 1.056, 0.262)
        for p, r in zip(rim, rim[1:] + rim[:1]):
            b.face([p, r, hollow], (0, 0.3, 1))
        palm, b = b, Block()
        palm.skin([rim, [p + Vector((0, -0.022, -0.034)) for p in rim]], caps=(False, True))
        # Index finger first: each one lower, and nearer the middle, than the last.
        for (x0, y0, z0), (x1, y1, z1), (x2, y2, z2), r in (((0.102, 1.070, 0.280), (0.080, 1.052, 0.318), (0.034, 1.045, 0.332), 0.0110), ((0.096, 1.050, 0.278), (0.068, 1.029, 0.316), (0.021, 1.025, 0.332), 0.0110),
                                                            ((0.084, 1.030, 0.276), (0.055, 1.008, 0.310), (0.011, 1.006, 0.325), 0.0105), ((0.068, 1.010, 0.272), (0.040, 0.990, 0.300), (0.009, 0.989, 0.314), 0.0095)):
            b.limb([q(x0, y0, z0), q(x1, y1, z1), q(x2, y2, z2)], [(0.011, r), (0.011, r), (0.009, r * 0.85)])
        b.limb([q(0.088, 1.090, 0.250), q(0.101, 1.092, 0.290), q(0.095, 1.084, 0.326)], [(0.013, 0.014), (0.014, 0.014), (0.010, 0.010)])
        b.limb([q(0.122, 1.030, 0.150), q(0.082, 1.066, 0.250)], [(0.026, 0.021), (0.030, 0.020)], caps=(False, True))
        fingers.tris += b.tris
        b = palm
    return b, fingers


# Half of the face in firm planes, row by row from the hair to under the chin, each row from the middle to the ear.
FACE = [
    [(0, 0.074, 0.058), (0.016, 0.072, 0.056), (0.046, 0.054, 0.038), (0.062, 0.036, 0.006)],
    [(0, 0.030, 0.070), (0.014, 0.033, 0.070), (0.048, 0.028, 0.046), (0.064, 0.018, 0.006)],
    [(0, 0.018, 0.070), (0.012, 0.016, 0.054), (0.046, 0.016, 0.038), (0.062, 0.006, 0.006)],
    [(0, -0.018, 0.094), (0.015, -0.010, 0.062), (0.044, -0.008, 0.046), (0.060, -0.014, 0.006)],
    [(0, -0.030, 0.071), (0.016, -0.028, 0.063), (0.042, -0.032, 0.040), (0.054, -0.040, 0.004)],
    [(0, -0.046, 0.073), (0.014, -0.046, 0.065), (0.034, -0.054, 0.036), (0.046, -0.060, 0.002)],
    [(0, -0.060, 0.063), (0.012, -0.061, 0.059), (0.027, -0.068, 0.034), (0.036, -0.075, 0.000)],
    [(0, -0.078, 0.066), (0.012, -0.079, 0.060), (0.022, -0.082, 0.034), (0.029, -0.086, 0.000)],
    [(0, -0.090, 0.046), (0.009, -0.090, 0.042), (0.016, -0.091, 0.026), (0.022, -0.092, 0.000)],
]


def bowed(x, y, z):
    c, s = math.cos(BOW), math.sin(BOW)
    return HEAD + Vector((x, c * y - s * z, s * y + c * z))


def unbowed(p):
    c, s = math.cos(BOW), math.sin(BOW)
    y, z = p.y - HEAD.y, p.z - HEAD.z
    return p.x, c * y + s * z, -s * y + c * z


def sheet(b, rows):
    for r0, r1 in zip(rows, rows[1:]):
        for i in range(len(r0) - 1):
            m = (r0[i] + r1[i + 1]) / 2 - HEAD
            b.quad(r0[i], r0[i + 1], r1[i + 1], r1[i], (m.x, m.y * 0.5, m.z))


def head(s):
    b, (fx, fy) = Block(), s["face"]
    for m in (-1, 1):
        sheet(b, [[bowed(x * m * fx, y * fy, z) for x, y, z in row] for row in FACE])
    b.skin([oval(1.25, 0.048, 0.050, 6, 30), [(x, y, z + 0.030) for x, y, z in oval(1.385, 0.040, 0.040, 6, 30)]])
    return b


def hair(s):
    """A plain band of two planes a side, parted in the middle and drawn back over the temples."""
    b, (fx, fy) = Block(), s["face"]
    low = [(0.0, 0.060, 0.060), (0.034, 0.042, 0.054), (0.062, 0.008, 0.022), (0.069, -0.046, 0.004)]
    for m in (-1, 1):
        q = lambda x, y, z: bowed(x * m * fx, y * fy, z)
        rows = [[q(x, y + 0.060 * k, z - 0.028) for (x, y, z), k in zip(low, (1.0, 1.0, 0.8, 0.0))], [q(x * 1.02, y + 0.030 * k, z + 0.006) for (x, y, z), k in zip(low, (1.0, 1.0, 0.7, 0.0))],
                [q(x, y, z + 0.014) for x, y, z in low], [q(x * 0.96, y - 0.002, z - 0.010) for x, y, z in low]]
        sheet(b, rows)
    return b


def sun(s):
    b, seg = Block(), s["disc"]
    ring = lambda r, z: [SUN + Vector((r * math.cos(2 * math.pi * (i + 0.5) / seg), r * math.sin(2 * math.pi * (i + 0.5) / seg), z)) for i in range(seg)]
    rows = [ring(0.0, 0.010), ring(0.160, 0.010), ring(0.164, 0.036), ring(0.204, 0.038), ring(DISC, 0.026)]
    for a, c in zip(rows, rows[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            b.face([a[i], c[i], c[j]] if a is rows[0] else [a[i], a[j], c[j], c[i]], (0, 0, 1))
    b.skin([rows[-1], ring(DISC, 0.0)])
    b.face(ring(DISC, 0.0), (0, 0, -1))
    put = lambda t, r, z: SUN + Vector((r * math.cos(t), r * math.sin(t), z))
    for k in range(s["spokes"]):
        t, w = 2 * math.pi * (k + 0.5) / s["spokes"], 1.9 / s["spokes"]
        b.skin([[put(t - w, 0.158, 0.009), put(t + w, 0.158, 0.009), put(t + w * 0.8, 0.07, 0.009), put(t - w * 0.8, 0.07, 0.009)],
                [put(t - w * 0.62, 0.150, 0.026), put(t + w * 0.62, 0.150, 0.026), put(t + w * 0.5, 0.07, 0.020), put(t - w * 0.5, 0.07, 0.020)]], caps=(False, True))
    for k in range(s["rays"]):
        t = math.radians(-10 + 200 / (s["rays"] - 1) * k)
        long, half = s["ray_long"][k % 2], s["ray_half"][k % 2]
        broken = k in s["broken"]
        tip, w = DISC + long * (0.42 if broken else 1.0), half * (0.62 if broken else 0.05)
        foot, skew = DISC * 0.97, 0.016 if broken else 0.0
        l0, r0, m0 = put(t + half, foot, 0.012), put(t - half, foot, 0.012), put(t, foot, 0.042)
        l1, r1, m1 = put(t + w, tip, 0.010), put(t - w * 0.7, tip + skew, 0.010), put(t, tip, 0.024 if broken else 0.014)
        side = Vector((-math.sin(t), math.cos(t), 0))
        b.face([l0, m0, m1, l1], side + Vector((0, 0, 1)))
        b.face([r0, m0, m1, r1], -side + Vector((0, 0, 1)))
        b.face([l0, r0, r1, l1], (0, 0, -1))
        b.face([l1, m1, r1], (math.cos(t), math.sin(t), 0))
    return b


def plinth(s):
    """Square, with one straight cut at each corner, deeper where a piece has come off."""
    b = Block()

    def ring(y, r, worn=1.0):
        out = []
        for side, chip in enumerate(s["chips"]):
            c, d = ((1, 0), (0, 1), (-1, 0), (0, -1))[side]
            q = max(0.006, chip * worn)
            for x, z in ((r - q, r), (r, r - q)):
                out.append((x * c + z * d, y, z * c - x * d))
        return out
    rows = [ring(0.0, 0.300, 0.8), ring(0.060, 0.300), ring(0.078, 0.282, 0.8), ring(0.078, 0.250, 0.3), ring(0.094, 0.230, 0.3), ring(0.262, 0.226, 0.3), ring(0.274, 0.252, 0.6), ring(0.306, 0.252, 1.2), ring(0.320, 0.240, 1.2)]
    b.skin(rows, caps=(False, True))
    return b


def sign():
    """Her sign on the front: a rising sun over an open hand."""
    b = Block()

    def raised(points):
        c = sum((Vector((x, y, 0)) for x, y in points), Vector()) / len(points)
        near = [(x, y, 0.220) for x, y in points]
        far = [(c.x + (x - c.x) * 0.90, c.y + (y - c.y) * 0.90, 0.246) for x, y in points]
        b.skin([near, far], caps=(False, True))
    raised([(-0.022, 0.102), (0.022, 0.102), (0.032, 0.120), (0.032, 0.140), (-0.032, 0.140), (-0.032, 0.120)])
    for i, tip in enumerate((0.166, 0.176, 0.176, 0.166)):
        x = -0.0320 + 0.0166 * i
        raised([(x, 0.141), (x + 0.0142, 0.141), (x + 0.0142, tip), (x, tip)])
    raised([(0.034, 0.112), (0.050, 0.130), (0.056, 0.150), (0.044, 0.150), (0.034, 0.134)])
    raised([(0.034 * math.cos(math.pi * i / 6), 0.196 + 0.030 * math.sin(math.pi * i / 6)) for i in range(7)])
    for a in (0, 45, 90, 135, 180):
        t = math.radians(a)
        d, w = Vector((math.cos(t), math.sin(t))), Vector((-math.sin(t), math.cos(t)))
        p, q = d * 0.043, d * 0.062
        raised([(v.x, 0.199 + v.y) for v in (p - w * 0.008, q - w * 0.005, q + w * 0.005, p + w * 0.008)])
    return b


def build(s):
    """Every part's name and its stone."""
    m, m_in = mantle(s)
    v, v_in = veil(s)
    sl, sl_in = sleeves(s)
    palms, fingers = hands()
    return [("gown", gown(s)), ("cord", cord(s)), ("mantle", m), ("lining", m_in), ("veil", v), ("lining", v_in), ("sleeves", sl), ("lining", sl_in), ("palms", palms), ("hands", fingers),
             ("face", head(s)), ("hair", hair(s)), ("sun", sun(s)), ("plinth", plinth(s)), ("sign", sign())]
