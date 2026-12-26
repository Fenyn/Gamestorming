"""The props of the desert and tomb rooms."""
import math

import numpy as np

import draw_rooms as R
from cuts_cave import stub
from room_cuts import Cut, Lid, ball, box, extrude, figure, prop, puff, tones, turn, turned

SHAPE = ((1, 0.55), (0.94, 0.7), (0.78, 0.94), (0.58, 1.0), (0.3, 0.82), (0, 0.48))
SAND = "5b3f33 7a5642 96704f b08a5f c29d6c d2b07c e0c290 eed6a8"
OAK = "2c1b16 40281e 553629 6a4634 7d5641 91684f a67c60 bb9275"


def jar(m, path, lid, body, H, r, at=(0, 0, 0), yaw=0.0, open_top=0.0, sag=5):
    m.place = turn(yaw=yaw, at=at)
    turned(m, [(y * H, q * r) for y, q in SHAPE], Cut(path, *body, sag=sag, wrap=True), None if open_top else Lid(path, *lid, even=True), 10, mouth=open_top)
    m.place = turn()


RED = ("desert/jar_red", (19, 7, 14, 11), (4, 14, 36, 40))
GREEN = ("desert/jar_green", (17, 6, 12, 10), (3, 12, 31, 33))
AMPHORA = ("desert/amphora", (12, 6, 6, 4), (2, 12, 22, 38))


def amphora(m, at, s=1.0, yaw=0.0):
    m.place = turn(yaw=yaw, at=at)
    r = 0.17 * s
    turned(m, [(0.62 * s, r * 0.55), (0.57 * s, r * 0.42), (0.5 * s, r * 0.5), (0.42 * s, r * 0.95), (0.3 * s, r), (0.12 * s, r * 0.72), (0, r * 0.4)],
           Cut("desert/amphora", 3, 8, 21, 38, wrap=True), None, 9, mouth=0.1)
    m.place = turn()


def jars():
    jar(prop("desert/jar_red", 0.85, True, "tomb"), *RED, 0.72, 0.33)
    jar(prop("desert/jar_green", 0.9, True, "desert"), *GREEN, 0.74, 0.36)
    m = prop("desert/amphorae", 0.8, True, "desert")
    amphora(m, (-0.2, 0, -0.04), 1.05)
    amphora(m, (0.2, 0, 0.05), 1.05, 70)
    m = prop("desert/jars_low", 1.05, True, "tomb")
    jar(m, *RED, 0.66, 0.29, (0.16, 0, -0.18), 40)
    jar(m, *RED, 0.6, 0.28, (-0.14, 0, 0.18))
    m = prop("tomb/jar_broken", 0.75, True, "tomb")
    jar(m, "tomb/jar_broken", (17, 6, 11, 9), (3, 10, 31, 34), 0.6, 0.3)
    m = prop("desert/jars", 1.35, True, "desert")
    rug = Cut("desert/jars", 2, 63, 93, 69)
    box(m, (1.2, 0.025, 0.95), (0, 0, 0), rug, rug, Cut("desert/jars", 34, 60, 70, 69, fit=True))
    jar(m, *RED, 0.62, 0.28, (-0.38, 0.02, -0.24))
    jar(m, *GREEN, 0.72, 0.33, (0.32, 0.02, -0.2), 30)
    jar(m, *GREEN, 0.5, 0.24, (-0.36, 0.02, 0.24), 80)
    for x, z in ((-0.02, -0.02), (0.38, 0.28)):
        jar(m, "desert/jar_red", (19, 7, 14, 11), (4, 14, 36, 40), 0.42, 0.18, (x, 0.02, z), open_top=0.14)
    for x, z in ((-0.06, 0.32), (0.13, 0.22)):
        m.place = turn(at=(x, 0.02, z))
        turned(m, [(0.3, 0.05), (0.25, 0.03), (0.17, 0.045), (0.07, 0.1), (0.0, 0.07)], Cut("desert/jars", 32, 50, 44, 68, wrap=True), None, 8, mouth=0.06)
    m = prop("tomb/gold_jar", 0.8, True, "tomb")
    gold = ("tomb/gold_jar", (15, 9, 10, 7), (3, 14, 28, 36))
    jar(m, *gold, 0.62, 0.28, open_top=0.2)
    m = prop("tomb/gold_jars", 1.15, True, "tomb")
    jar(m, *gold, 0.72, 0.31, (0, 0, -0.12), open_top=0.2)
    for x, yaw in ((-0.27, 30), (0.27, -30)):
        m.place = turn(yaw=yaw, at=(x, 0, 0.2))
        turned(m, [(0.44, 0.065), (0.38, 0.05), (0.27, 0.12), (0.14, 0.13), (0, 0.06)], Cut("tomb/gold_jars", 2, 32, 16, 55, wrap=True), None, 8, mouth=0.08)
    m = prop("desert/barrel", 1.05, True, "desert")
    from cuts_crypt import STAVES
    turned(m, STAVES, Cut("desert/barrel", 5, 18, 35, 43, sag=8, wrap=True), Lid("desert/barrel", 20, 13, 15, 10))


def crates():
    orange, melon = Cut("desert/crate_oranges", 10, 6, 14, 10), Cut("desert/crate_melons", 14, 4, 26, 13, wrap=True)
    for kind in ("cloth", "melons", "oranges"):
        m = prop(f"desert/crate_{kind}", 0.95, True, "desert")
        crate(m, kind, orange, melon, (0, 0, 0), 1.0)


def crate(m, kind, orange, melon, at, s):
    p = f"desert/crate_{kind}"
    H = 0.44 * s
    m.place = turn(at=at)
    face = Cut("desert/crate_melons", 1, 26, 32, 46)
    box(m, (0.72 * s, H, 0.62 * s), (0, 0, 0), face, top=R.dark)
    tones[R.WOOD] = OAK
    for z in (0.3 * s, -0.3 * s):
        R.bar(m, (-0.36 * s, H, z), (0.36 * s, H, z), 0.04, R.beam, 1)
    for x in (0.35 * s, -0.35 * s):
        R.bar(m, (x, H, -0.31 * s), (x, H, 0.31 * s), 0.04, R.beam, 1)
    rng = np.random.default_rng(3)
    if kind == "melons":
        for x, z, y in ((-0.17, 0.13, 0), (0.17, 0.13, 0), (-0.17, -0.14, 0), (0.17, -0.14, 0), (0, 0, 0.15)):
            base = m.place
            m.place = (base[0] @ turn(pitch=70, yaw=rng.uniform(0, 180))[0], base[1] + np.array((x, H * 1.02 / 1 + y, z)) * (s, 1, s))
            ball(m, (0, 0, 0), 0.155 * s, melon, squash=1.15)
            m.place = base
    elif kind == "oranges":
        for k in range(12):
            ball(m, (((k % 4) - 1.5) * 0.155 * s, H + 0.02, (k // 4 - 1) * 0.17 * s), 0.085 * s, orange, 6)
        for x, z in ((-0.15, 0.08), (0.08, 0.1), (0.0, -0.09), (0.2, -0.07)):
            ball(m, (x * s, H + 0.12 * s, z * s), 0.085 * s, orange, 6)
    elif kind == "cloth":
        lift = rng.uniform(0, 0.07, (6, 6))
        cloth = Cut(p, 8, 6, 26, 15, fit=True)

        def point(u, v):
            x, z = (u - 0.5) * 0.82, (v - 0.5) * 0.74
            r = max(abs(u - 0.5), abs(v - 0.5)) * 2
            down = 0.0 if r < 0.75 else 0.22 + (0.16 if v == 1 and abs(u - 0.6) < 0.15 else 0)
            return (x, H + 0.05 + lift[round(v * 5)][round(u * 5)] + 0.08 * (1 - r) - down, z)
        m.sheet(5, 5, point, cloth, 1)
    m.place = turn()


def cart(path, tall, theme, tone, spoked, hay=False):
    """A two-wheeled cart, its shafts to +x."""
    m = prop(path, tall, False, theme)
    tones[R.WOOD] = tone
    tones[R.STAVE] = tone
    x, z, H, t, f = 0.56, 0.34, 0.46, 0.045, 0.07
    m.place = turn(roll=-7, at=(-0.18, 0.62, 0))
    P = lambda sx, sz, y, g=0.0: np.array((sx * (x + f * y / H - g), y, sz * (z + f * y / H - g)))
    for a, b, n in (((-1, 1), (1, 1), (0, 0, 1)), ((1, -1), (-1, -1), (0, 0, -1)), ((1, 1), (1, -1), (1, 0, 0)), ((-1, -1), (-1, 1), (-1, 0, 0))):
        m.quad(P(*a, H), P(*b, H), P(*b, 0), P(*a, 0), R.boards, 1, n)
        m.quad(P(*b, H, t), P(*a, H, t), P(*a, 0.04, t), P(*b, 0.04, t), R.boards, 2, [-c for c in n])
        m.quad(P(*a, H, t), P(*b, H, t), P(*b, H, -0.012), P(*a, H, -0.012), R.beam, 9, (0, 1, 0))
    m.quad((-x, 0.04, -z), (x, 0.04, -z), (x, 0.04, z), (-x, 0.04, z), R.boards, 3, (0, 1, 0))
    m.quad((-x, 0, -z), (x, 0, -z), (x, 0, z), (-x, 0, z), R.boards, 3, (0, -1, 0))
    if hay:
        rng = np.random.default_rng(8)
        lift = rng.uniform(-0.05, 0.07, (8, 8))
        straw = Cut("desert/hay_cart", 14, 6, 62, 36, fit=True)

        def point(u, v):
            a, b = u * 2 - 1, v * 2 - 1
            r = max(abs(a), abs(b))
            return (a * 0.68, 0.36 + 0.42 * (1 - r ** 3) + lift[round(v * 7)][round(u * 7)], b * 0.46)
        m.sheet(7, 7, point, straw, 1)
        fringe = Cut("desert/hay_cart", 8, 30, 62, 46, holes=True)
        for s in (1, -1):
            m.quad((-0.66, 0.52, s * 0.43), (0.66, 0.52, s * 0.43), (0.66, 0.24, s * 0.46), (-0.66, 0.24, s * 0.46), fringe, 0, (0, 0.5, s))
            m.quad((s * 0.66, 0.52, 0.42), (s * 0.66, 0.52, -0.42), (s * 0.7, 0.24, -0.42), (s * 0.7, 0.24, 0.42), fringe, 0, (s, 0.5, 0))
    for s in (1, -1):
        R.bar(m, (-0.5, -0.03, s * 0.24), (0.5, -0.03, s * 0.24), 0.06)
        for q in (-0.4, 0.4):
            m.quad((q - 0.03, H, s * (z + f + 0.012)), (q + 0.03, H, s * (z + f + 0.012)), (q + 0.03, 0, s * (z + 0.012)), (q - 0.03, 0, s * (z + 0.012)), R.beam, 6, (0, 0, s))
    m.place = turn()
    for s in (1, -1):
        R.bar(m, (0.3, 0.55, s * 0.27), (1.12, 0.16, s * 0.29), 0.05)
    R.bar(m, (-0.2, 0.5, -0.5), (-0.2, 0.5, 0.5), 0.06)
    for s in (1, -1):
        if spoked:
            R.wheel(m, (-0.2, 0.5, s * 0.48), 0.5, 0.07)
            continue
        m.place = turn(pitch=90, at=(-0.2, 0.5, s * 0.48))
        m.lathe([(0.035, 0.5), (-0.035, 0.5)], 14, R.tyre, 1, smooth=False)
        m.disc(0.035, 0.5, 14, planks, 1)
        m.disc(-0.035, 0.5, 14, planks, 1, up=-1)
        m.place = turn()
        for d in (1, -1):
            R.bar(m, (-0.64, 0.34, s * 0.48 + d * 0.05), (0.24, 0.66, s * 0.48 + d * 0.05), 0.07, R.beam, 1)


def planks(w, h, rng):
    """Boards cut to a disc."""
    ramp, s = R.boards(w, h, rng)
    X, Y = np.meshgrid((np.arange(w) + 0.5) / w * 2 - 1, (np.arange(h) + 0.5) / h * 2 - 1)
    s[np.hypot(X, Y) > 0.88] -= 1.4
    return ramp, s


def well():
    p = "desert/well"
    m = prop(p, 2.05, False, "desert")
    n, r, H = 14, 0.78, 0.74
    m.lathe([(H, r), (0, r * 1.02)], n, Cut(p, 4, 56, 82, 80, sag=15, wrap=True), 1, smooth=False)
    tones[R.STONE] = "4a3a26 63502f 7d683f 97824f ad9861 c0ac76 d2c08e e4d5a9"
    m.lathe([(H + 0.004, r * 0.74), (H, r)], n, R.rimtop, 1, smooth=False)
    m.lathe([(H, r * 0.74), (0.1, r * 0.74)], n, Cut(p, 24, 26, 60, 60, fit=True), 1, inward=True)
    m.disc(0.1, r * 0.74, n, R.dark, 1)
    tones[R.WOOD] = OAK
    for s in (1, -1):
        R.bar(m, (s * 0.72, 0.4, 0), (s * 0.72, 1.62, 0), 0.1, R.beam, 1)
    R.bar(m, (-0.84, 1.48, 0), (0.92, 1.48, 0), 0.08, R.beam, 1)
    R.bar(m, (0.9, 1.3, 0), (0.9, 1.66, 0), 0.05, R.beam, 1)
    rope = Cut(p, 45, 30, 48, 60, turned=1)
    for k in range(6):
        x = -0.22 + k * 0.065
        m.place = turn(roll=96, at=(x, 1.48, 0))
        m.lathe([(0.028, 0.075), (-0.028, 0.075)], 7, rope, 1)
        m.place = turn()
    R.bar(m, (0.13, 1.44, 0.05), (0.13, 0.12, 0.05), 0.045, rope, 1)


def stalls():
    for name in "abcd":
        p = f"desert/stall_{name}"
        m = prop(p, 3.0, False, "desert")
        tones[R.WOOD] = "2a2024 3c2f2f 50403c 645048 776156 8b7466 a08878 b79e8c"
        w, d, eave, ridge = 1.18, 0.8, 1.98, 2.3
        for s, (x0, x1) in ((-1, (2, 76)), (1, (80, 154))):
            e = [(s * w, eave, -d), (0, ridge, -d), (0, ridge, d), (s * w, eave, d)]
            up = (s * 0.27, 1, 0)
            a, b, c, q = (e if s < 0 else (e[1], e[0], e[3], e[2]))
            m.quad(a, b, c, q, Cut(p, x0, 16, x1, 104), 0, up)
            for z in (d, -d):
                hem = [np.array((s * w, eave, z)), np.array((0, ridge, z))]
                if s > 0:
                    hem.reverse()
                m.quad(hem[0], hem[1], hem[1] - (0, 0.2, 0), hem[0] - (0, 0.26, 0), Cut(p, 4 if s < 0 else 130, 112, 26 if s < 0 else 152, 128, fit=True), 0, (0, 0, z))
            m.quad((s * w, eave, d), (s * w, eave, -d), (s * w, eave - 0.24, -d), (s * w, eave - 0.24, d), Cut(p, 4 if s < 0 else 130, 112, 26 if s < 0 else 152, 128, fit=True), 0, (s, 0, 0))
            for z in (d - 0.05, -d + 0.05):
                R.bar(m, (s * (w - 0.05), 0, z), (s * (w - 0.05), eave, z), 0.09, R.beam, 1)
        top = {"a": (32, 154, 123, 181), "b": (98, 154, 123, 181), "c": (32, 154, 123, 181), "d": (32, 129, 123, 158)}[name]
        H = 0.72
        tones[R.WOOD] = OAK
        face = R.beam
        box(m, (1.45, 0.07, 0.62), (0, H - 0.07, 0.16), face, face, Cut(p, *top, fit=name == "b"))
        for x in (-0.64, 0.64):
            for z in (-0.08, 0.4):
                R.bar(m, (x, 0, z), (x, H - 0.05, z), 0.1, R.beam, 1)
        if name == "b":
            orange, melon = Cut("desert/crate_oranges", 10, 6, 14, 10), Cut("desert/crate_melons", 14, 4, 26, 13, wrap=True)
            crate(m, "oranges", orange, melon, (-0.42, H, 0.16), 0.66)
            crate(m, "melons", orange, melon, (0.36, H, 0.16), 0.66)
            red = Cut(p, 59, 153, 64, 159)
            for x, z in ((-0.06, 0.05), (0.03, 0.12), (-0.04, 0.24), (-0.02, 0.34)):
                ball(m, (x, H + 0.05, z), 0.055, red, 6)
        if name == "d":
            puff(m, p, 0.0156, 0.9, box=(31, 127, 44, 140), mid=37, ground=140, at=(-0.6, H, -0.02), step=4, sides=4)
            R.bar(m, (0.0, H, 0.1), (0.0, H + 0.38, 0.1), 0.035, R.beam, 1)
            R.bar(m, (-0.24, H + 0.35, 0.1), (0.24, H + 0.37, 0.1), 0.03, R.beam, 1)
            for x in (-0.21, 0.21):
                m.place = turn(at=(x, H + 0.16, 0.1))
                m.lathe([(0.05, 0.07), (0, 0.04)], 7, R.beam, 1)
                m.disc(0.05, 0.07, 7, R.dark, 1)
                m.place = turn()
                R.bar(m, (x, H + 0.2, 0.1), (x, H + 0.36, 0.1), 0.012, R.beam, 1)


def dry_plants():
    for path, tall in (("desert/barrel_cactus", 1.05), ("desert/barrel_cactus_low", 0.45)):
        m = prop(path, tall, True, "desert")
        H = {1.05: 54, 0.45: 35}[tall]
        puff(m, path, tall / H * 0.92, 1.0, step=6, sides=7)
        for k in range(14):             # raised ribs
            a = k / 14 * math.tau
            r, h = 17 * tall / H * 0.9, tall * 0.86
            pts = [(r * 0.62, h * 0.99), (r * 0.98, h * 0.78), (r * 1.05, h * 0.45), (r * 0.86, h * 0.08)]
            for (r0, y0), (r1, y1) in zip(pts, pts[1:]):
                at = lambda q, y, t: (math.sin(t) * q, y, math.cos(t) * q)
                for t in (-0.09, 0.09):
                    m.quad(at(r0 * 1.07, y0, a), at(r0 * 0.97, y0, a + t), at(r1 * 0.97, y1, a + t), at(r1 * 1.07, y1, a), Cut(path, 15, 12, 20, 30), 0, at(1, 0.2, a + t * 6))
    m = prop("desert/agave", 0.55, True, "desert")
    tones[R.RUBBLE] = "39402a 4d5633 62693c 787d48 8d9056 a2a367 b7b67c cccb95"
    rng = np.random.default_rng(6)
    for k in range(26):
        a = k * 2.399
        up = 0.25 + 1.1 * (k / 26)
        L = rng.uniform(0.3, 0.4)
        d = np.array((math.sin(a) * math.cos(up), math.sin(up), math.cos(a) * math.cos(up)))
        s = np.array((math.cos(a), 0, -math.sin(a))) * 0.022
        m.quad(d * L - s * 0.05, d * L + s * 0.05, d * 0.03 + s, d * 0.03 - s, blade, k % 2, (d[0] * -0.3, 1, d[2] * -0.3))
    m = prop("desert/bones_a", 0.5, True, "desert")
    R.head(m, (-0.13, 0, 0.0), -30, roll=70, size=1.0)
    ribs(m, 0.08, 0.02)
    m = prop("desert/bones_b", 0.8, True, "tomb")
    R.head(m, (-0.27, 0, -0.1), 40, roll=-80, size=1.0)
    ribs(m, 0.02, 0.0)
    for a, b in (((0.2, 0.02, 0.04), (0.34, 0.02, 0.18)), ((0.34, 0.02, 0.18), (0.28, 0.02, 0.34)), ((-0.1, 0.02, -0.2), (0.1, 0.02, -0.28)), ((-0.3, 0.02, 0.14), (-0.12, 0.02, 0.26))):
        R.bar(m, a, b, 0.03, R.bone, 4)


def ribs(m, x, z):
    for i, (dx, r, h) in enumerate(((0.0, 0.07, 0.08), (0.05, 0.08, 0.1), (0.1, 0.075, 0.09), (0.15, 0.06, 0.07))):
        R.rib(m, (x + dx, 0, z), 78 + i * 4, r, h)
    m.place = turn()
    R.bar(m, (x - 0.02, 0.015, z), (x + 0.2, 0.015, z), 0.025, R.bone, 4)
    R.bar(m, (x + 0.02, 0.015, z + 0.16), (x + 0.18, 0.015, z + 0.2), 0.025, R.bone, 4)


def blade(w, h, rng):
    s = np.full((h, w), 4.0) + np.linspace(1.6, -2.4, h)[:, None]
    s[:, : max(1, w // 2)] += 0.9
    return R.RUBBLE, s


# ---- the halls under the pyramid

def columns():
    for path, theme in (("tomb/column_sand", "tomb"), ("tomb/column_teal", "tomb")):
        m = prop(path, 3.3, False, theme)
        rings = [(3.2, 0.45), (3.06, 0.45), (3.0, 0.41), (0.2, 0.42), (0.14, 0.47), (0.0, 0.47)]
        m.lathe(rings, 14, Cut(path, 4, 10, 46, 156, sag=9, wrap=True), 1)
        tones[R.STONE] = SAND if path.endswith("sand") else "2a2620 3a352c 4b443a 5d5447 6f6555 827763 968b75 aca189"
        m.disc(3.2, 0.45, 14, R.stone, 1)
    p = "desert/obelisk"
    m = prop(p, 3.5, False, "tomb")
    base = Cut(p, 1, 150, 49, 167)
    ledge = Cut(p, 6, 142, 44, 146)
    for w, h, y in ((1.0, 0.24, 0), (0.86, 0.2, 0.24), (0.72, 0.16, 0.44)):
        box(m, (w, h, w), (0, y, 0), base, base, ledge)
    shaft = Cut(p, 13, 24, 37, 138)
    box(m, (0.56, 2.3, 0.56), (0, 0.6, 0), shaft, taper=(0.84, 0.84))
    tip = Cut(p, 13, 4, 24, 21)
    q, y = 0.24, 2.9
    ring = [(-q, y, q), (q, y, q), (q, y, -q), (-q, y, -q)]
    for k in range(4):
        a, b = np.array(ring[k]), np.array(ring[(k + 1) % 4])
        peak = np.array((0, y + 0.42, 0))
        n = (a + b) / 2 * (1, 0, 1)
        m.quad(peak, peak + (b - a) * 0.02, b, a, tip, 0, (n[0], 0.16, n[2]))


def treasures():
    p = "tomb/coffin_gold"
    m = prop(p, 2.2, False, "tomb")
    puff(m, p, 2.2 / 102 * 0.94, 0.6, step=8, sides=7, back=(10, 60, 34, 96), at=(0, 0.04, 0))
    foot = Cut(p, 12, 92, 32, 100)
    box(m, (0.62, 0.1, 0.5), (0, 0, 0), foot)
    p = "tomb/basin_teal"
    m = prop(p, 2.1, False, "tomb")
    px = 2.1 / 119
    extrude(m, p, (0, 0, 50, 75), px, 0.16, (0, 0.45, -0.22), 25, 75)
    box(m, (0.84, 0.46, 0.16), (0, 0, -0.22), Cut(p, 6, 40, 44, 66), Cut(p, 1, 20, 5, 60))
    m.place = turn(at=(0, 0, 0.12))
    m.lathe([(0.56, 0.44), (0.42, 0.44), (0.0, 0.34)], 14, Cut(p, 3, 78, 47, 103, sag=12, wrap=True), 1)
    tones[R.STONE] = "4a4038 63564b 7d6d5f 978575 ae9c8a c3b29f d6c8b5 e8ddcc"
    m.lathe([(0.564, 0.35), (0.56, 0.44)], 14, R.rimtop, 1, smooth=False)
    m.lathe([(0.564, 0.35), (0.46, 0.35)], 14, R.rimtop, 1, inward=True)
    m.disc(0.48, 0.355, 14, Cut(p, 14, 77, 36, 85), 1)


def spear(m, path, px, mid, ground, lift, top, foot, x0, x1, flip=0):
    """The shaft and the leaf blade, a little in front of the figure's hand."""
    F = lambda x: flip - x if flip else x
    M = flip - mid if flip else mid
    at = lambda x, y: ((F(x) - M) * px, lift + (ground - y) * px, 0.06)
    a, b = sorted((F(x0 - 2), F(x0 + 2)))
    R.bar(m, at(x1, foot), at(x0, top + 26), 0.055, Cut(path, a, 100, b, 180, turned=1), 1)
    a, b = sorted((F(x0 - 4), F(x0 + 5)))
    puff(m, path, px, 0.45, box=(a, top, b, top + 32), mid=M, ground=ground, at=(0, lift, 0.06), step=5, sides=4)


def king():
    """A seated king with his hands on his knees. The sprite looks down on his lap, so the lap is built and the rest is cut."""
    p = "tomb/king_seated"
    m = prop(p, 3.6, False, "tomb")
    px, seat = 0.0162, 1.26
    tones[R.STONE] = SAND
    stone = Cut(p, 26, 164, 55, 200)
    box(m, (1.28, 0.14, 1.36), (0, 0, 0.04), Cut(p, 2, 226, 79, 232), R.stone, R.stone)
    box(m, (1.22, seat - 0.3, 0.8), (0, 0.12, -0.2), stone, R.stone, R.stone)
    box(m, (1.22, 0.62, 0.16), (0, seat - 0.2, -0.54), R.stone)
    parts = [((4, 44, 78, 112), 0.6, -0.16, (20, 74, 60, 104)), ((14, 0, 67, 64), 0.72, -0.1, (18, 4, 62, 24))]
    figure(m, p, px, 40, 112, seat - 0.12, parts)
    skin = Cut(p, 6, 60, 18, 118, wrap=True)
    for s in (-1, 1):
        m.place = turn(pitch=90, at=(s * 0.38, seat - 0.12, -0.2))
        m.lathe([(0.72, 0.17), (0.6, 0.2), (0, 0.22)], 9, skin, 1)
        m.disc(0.72, 0.17, 9, skin, 1)
        m.place = turn()
        x0 = 5 if s < 0 else 55
        figure(m, p, px, 40, 226, 0.14, [((x0, 154, x0 + 21, 220), 1.0, 0.42), ((x0, 204, x0 + 21, 227), 1.7, 0.5)])
        stub(m, (s * 0.52, 2.18, -0.16), (s * 0.54, 1.62, -0.06), 0.15, 0.13, skin, 8)
        stub(m, (s * 0.54, 1.66, -0.08), (s * 0.42, 1.4, 0.36), 0.13, 0.1, skin, 8)
        ball(m, (s * 0.52, 2.16, -0.16), 0.17, skin)
        ball(m, (s * 0.41, 1.37, 0.4), 0.12, Cut(p, 6, 120, 19, 139), squash=0.8)


def crag():
    """Boulders heaped on each other."""
    m = prop("trees/desert_crag", 2.3, True, "desert")
    tones[R.RUBBLE] = "3f3120 54432c 69553a 7b6646 8c7752 9d8862 ae9a74 c1ad88"
    rng = np.random.default_rng(12)
    k = 0
    for y, count, ring, size in ((-0.05, 6, 0.5, 0.72), (0.38, 5, 0.4, 0.68), (0.82, 4, 0.28, 0.62), (1.24, 3, 0.16, 0.56), (1.62, 1, 0.0, 0.6), (-0.05, 1, 0.0, 0.9), (0.6, 1, 0.0, 0.8)):
        for i in range(count):
            a = i / count * math.tau + y * 2
            R.lump(m, (math.sin(a) * ring, y, math.cos(a) * ring), size * rng.uniform(0.9, 1.1), 200 + k)
            k += 1


def build():
    jars(), crates(), cart("desert/cart", 1.7, "desert", OAK, False), cart("desert/hay_cart", 1.8, "desert", OAK, False, True)
    cart("forest/cart", 1.5, "forest", "3a2823 523a30 6a4d3e 82614d 98755d ac896e c0a084 d3b79b", True)
    well(), stalls(), dry_plants(), columns(), treasures(), king()
    crag()
