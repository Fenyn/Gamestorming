"""The props of the cave and swamp rooms."""
import math

import numpy as np

import draw_rooms as R
from cuts_crypt import HOOPS, ROCK_GREEN, STAVES
from room_cuts import Cut, Lid, box, figure, prop, puff, tones, turn, turned


def spires():
    for path, tall, rx in (("cave/spire_a", 1.45, 0.9), ("cave/spire_b", 1.4, 0.95), ("cave/spire_c", 1.45, 0.85), ("swamp/spire", 2.0, 0.85)):
        H = R_height(path)
        puff(prop(path, tall, True, "cave" if path[0] == "c" else "swamp"), path, tall / H, rx, step=9, sides=4, smooth=False)
    for path, tall in (("cave/slab_a", 0.42), ("cave/slab_b", 0.42)):
        puff(prop(path, tall, True, "cave"), path, tall / R_height(path), 0.8, step=6, sides=4, smooth=False)


def R_height(path):
    from room_cuts import sprite
    return sprite(path).shape[0]


def shard(m, at, lean, spin, r, tall, face, seed):
    """One crystal: a six-sided rod with a long point, leaning out by `lean` degrees."""
    m.place = turn(yaw=spin, pitch=lean, at=at)
    ring = lambda y, q: [np.array((math.sin(k / 6 * math.tau) * q, y, math.cos(k / 6 * math.tau) * q)) for k in range(7)]
    low, mid, tip = ring(-0.05, r * 0.72), ring(tall * 0.68, r), np.array((0, tall, 0))
    for k in range(6):
        n = low[k] + low[k + 1]
        m.quad(mid[k], mid[k + 1], low[k + 1], low[k], face[k % 2], seed, (n[0], 0.05, n[2]))
        m.quad(tip, tip + (mid[k + 1] - mid[k]) * 0.02, mid[k + 1], mid[k], face[2 + k % 2], seed, (n[0], r, n[2]))


def crystals():
    p = "cave/crystals"
    m = prop(p, 1.5, True, "cave")
    face = (Cut(p, 25, 20, 32, 40), Cut(p, 33, 20, 40, 40), Cut(p, 26, 6, 32, 18), Cut(p, 33, 6, 39, 18))
    for k, (x, z, lean, spin, r, tall) in enumerate(((0, 0, 3, 0, 0.17, 1.45), (-0.2, 0.05, 30, -80, 0.14, 1.05), (0.2, 0.04, 32, 85, 0.15, 1.15), (0.1, -0.12, 22, 160, 0.12, 1.1),
                                                     (-0.05, 0.2, 30, 5, 0.1, 0.62), (0.16, 0.2, 38, 45, 0.09, 0.6), (-0.18, 0.18, 40, -40, 0.09, 0.55), (-0.12, -0.18, 34, 215, 0.1, 0.7))):
        shard(m, (x, 0, z), lean, spin, r, tall, face, k % 2)


def mine():
    m = prop("cave/bridge_post", 1.1, False, "cave")
    m.lathe([(1.1, 0.1), (0.0, 0.12)], 8, Cut("cave/bridge_post", 1, 10, 10, 46, wrap=True), 1)
    m.disc(1.1, 0.1, 8, R.cut, 1)
    m.lathe([(1.0, 0.125), (0.94, 0.135), (0.82, 0.135), (0.78, 0.12)], 8, Cut("cave/bridge_post", 0, 1, 11, 10, wrap=True), 1)
    beam = Cut("cave/fallen_beam", 0, 0, 1, 1)
    beam = R.beam
    tones[R.WOOD] = "2c1d1c 402a26 54382f 6a4838 7d5743 916a50 a57d60 b99273"
    tones[R.RUBBLE] = ROCK_GREEN
    m = prop("cave/fallen_beam", 0.95, True, "cave")
    tones[R.WOOD] = "2c1d1c 402a26 54382f 6a4838 7d5743 916a50 a57d60 b99273"
    tones[R.RUBBLE] = ROCK_GREEN
    for k, (x, y, z, s) in enumerate(((-0.2, 0, -0.08, 0.46), (0.18, 0, -0.14, 0.44), (0.36, 0, 0.1, 0.26), (-0.42, 0, 0.18, 0.2), (0.02, 0.0, 0.32, 0.18), (0.0, 0.2, -0.2, 0.3))):
        R.lump(m, (x, y - 0.03, z), s, 70 + k)
    m.place = turn()
    R.bar(m, (-0.34, 0.03, 0.4), (0.3, 0.6, -0.18), 0.13, beam, 1)
    m = prop("cave/mine_cart", 1.0, True, "cave")
    tones[R.WOOD] = "2c1d1c 402a26 54382f 6a4838 7d5743 916a50 a57d60 b99273"
    tones[R.RUBBLE] = ROCK_GREEN
    tones[R.ENDS] = "1c1a20 2b2a31 3b3b44 4d4e58 5f626d 737782 898e98 a0a6ae"
    y0, H, x, z, f = 0.2, 0.42, 0.36, 0.27, 0.05
    P = lambda sx, sz, y, g=0.0: np.array((sx * (x + f * y / H - g), y0 + y, sz * (z + f * y / H - g)))
    for a, b, n in (((-1, 1), (1, 1), (0, 0, 1)), ((1, -1), (-1, -1), (0, 0, -1)), ((1, 1), (1, -1), (1, 0, 0)), ((-1, -1), (-1, 1), (-1, 0, 0))):
        m.quad(P(*a, H), P(*b, H), P(*b, 0), P(*a, 0), R.boards, 1, n)
        m.quad(P(*b, H, 0.04), P(*a, H, 0.04), P(*a, 0.02, 0.04), P(*b, 0.02, 0.04), R.boards, 2, [-c for c in n])
        m.quad(P(*a, H, 0.045), P(*b, H, 0.045), P(*b, H), P(*a, H), beam, 3, (0, 1, 0))
    for q in (-0.2, 0.2):
        for s in (1, -1):
            m.quad((q - 0.03, y0 + H, s * (z + f + 0.01)), (q + 0.03, y0 + H, s * (z + f + 0.01)), (q + 0.03, y0, s * (z + 0.01)), (q - 0.03, y0, s * (z + 0.01)), R.tyre, 6, (0, 0, s))
    for a, b in ((-0.24, 1), (0.24, 1), (-0.24, -1), (0.24, -1)):
        m.place = turn(pitch=90, at=(a, 0.13, b * 0.27))
        m.lathe([(0.025, 0.13), (-0.025, 0.13)], 10, R.tyre, 1, smooth=False)
        m.disc(0.025, 0.13, 10, R.cut, 2)
        m.disc(-0.025, 0.13, 10, R.cut, 2, up=-1)
    m.place = turn()
    R.bar(m, (-0.44, 0.24, 0.0), (0.44, 0.24, 0.0), 0.06, beam, 1)
    for k, (a, b, c, s) in enumerate(((-0.14, 0.42, 0.04, 0.3), (0.14, 0.4, -0.06, 0.32), (0.03, 0.5, 0.06, 0.22), (0.48, -0.02, 0.28, 0.16), (-0.42, -0.02, 0.36, 0.13))):
        R.lump(m, (a, b, c), s, 80 + k)


OLIVE = "1c2414 2e341c 3f4324 55552e 6a6638 817a48 968f5a aba56e"
BROWN = "2c2318 3f3122 54412c 6a5238 806545 977a55 ad9068 c2a67d"
MOSS = "142016 1f3318 2b4a22 37602c 447a38 559047 6aa65a 86bc74"


def logs():
    """Fallen trunks. The sprites lie at a slant; the bark is cut from them along the grain."""
    bark, old = OLIVE, BROWN
    for path, tall, L, r, skin, theme in (("swamp/log", 0.95, 1.15, 0.2, bark, "swamp"), ("swamp/log_mossy", 0.95, 1.15, 0.2, bark, "swamp"), ("swamp/log_branched", 1.2, 1.5, 0.22, bark, "swamp"),
                                          ("forest/log", 0.65, 1.35, 0.25, old, "forest"), ("forest/log_fallen", 1.0, 1.5, 0.23, old, "forest")):
        m = prop(path, tall, True, theme)
        tones[R.BARK], skin = skin, R.bark
        lying = lambda at, yaw=0, pitch=90: turn(yaw=yaw, pitch=pitch, at=at)
        m.place = lying((0, r * 0.92, 0), 90, 86)
        m.lathe([(L / 2, r * 0.86), (L / 4, r * 0.95), (-L / 4, r), (-L / 2, r * 1.08)], 9, skin, 1)
        hollow(m, L / 2, r * 0.86, 1, skin)
        hollow(m, -L / 2, r * 1.08, -1, skin)
        m.place = turn()
        stub(m, (0.12, r, 0.1), (0.3, 0.12, r + 0.24), 0.085, 0.05, skin)
        if path == "swamp/log_mossy":
            for k, (a, b, c) in enumerate(((-0.42, 0.24, 0.2), (-0.22, 0.38, -0.06), (0.05, 0.36, 0.1), (0.3, 0.36, -0.02), (0.36, 0.1, 0.26), (-0.1, 0.12, 0.28))):
                cap(m, (a, b - 0.02, c), 0.075 + 0.012 * (k % 3), 0.13, "swamp/shrooms", (9, 11, 16, 16))
        if path == "swamp/log_branched":
            for a, b, c, d in (((-0.5, 0.3, 0), (-0.62, 0.62, 0.04), (-0.86, 1.18, 0.1), 0.08), ((0.1, 0.36, 0), (0.36, 0.62, -0.1), (0.62, 1.0, -0.2), 0.075),
                               ((0.35, 0.33, 0.04), (0.66, 0.5, 0.16), (0.95, 0.78, 0.24), 0.07), ((-0.1, 0.3, -0.1), (-0.05, 0.55, -0.35), (0.1, 0.8, -0.5), 0.06)):
                stub(m, a, b, d, d * 0.75, skin)
                stub(m, b, c, d * 0.75, 0.018, skin)
    p = "forest/sawn_log"
    m = prop(p, 0.7, True, "forest")
    tones[R.BARK], skin = BROWN, R.bark
    m.place = turn(yaw=90, pitch=90, at=(0, 0.2, 0))
    m.lathe([(0.62, 0.23), (-0.62, 0.24)], 10, skin, 1)
    m.disc(0.62, 0.23, 10, R.cut, 1)
    m.disc(-0.62, 0.24, 10, R.cut, 2, up=-1)
    m.place = turn()
    m.quad((-0.6, 0.425, -0.12), (0.6, 0.415, -0.12), (0.6, 0.4, 0.14), (-0.6, 0.41, 0.14), Cut(p, 14, 4, 74, 16, fit=True), 0, (0, 1, 0.05))
    stub(m, (0.2, 0.2, 0.12), (0.34, 0.12, 0.42), 0.07, 0.05, skin)


def hollow(m, y, r, up, skin):
    """The rotten mouth of a log: a bright broken rim round a dark hole."""
    m.lathe([(y, r * 0.76), (y - 0.005, r)] if up > 0 else [(y + 0.005, r), (y, r * 0.76)], 9, skin, 1, smooth=False)
    m.lathe([(y, r * 0.76), (y - up * 0.16, r * 0.6)] if up > 0 else [(y - up * 0.16, r * 0.6), (y, r * 0.76)], 9, R.dark, 1, inward=True)
    m.disc(y - up * 0.15, r * 0.66, 9, R.dark, 1, up=up)


def stub(m, a, b, r0, r1, skin, sides=6):
    """A branch or root from a to b."""
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    L = np.linalg.norm(d)
    d = d / L
    s = np.cross(d, (0, 0, 1) if abs(d[2]) < 0.9 else (1, 0, 0))
    s /= np.linalg.norm(s)
    base, at = m.place
    m.place = (base @ np.stack((s, d, np.cross(s, d)), 1), at + base @ a)
    m.lathe([(L, r1), (0, r0)], sides, skin, 2)
    m.disc(L, r1, sides, skin, 2)
    m.place = (base, at)


def cap(m, at, r, tall, path, piece, squash=0.8):
    """A round mushroom on a stalk."""
    base, o = m.place
    m.place = (base, o + base @ np.array(at, float))
    m.lathe([(tall, r * 0.22), (0, r * 0.3)], 5, Cut("swamp/shrooms_grey", 23, 26, 28, 33), 1)
    paint = Cut(path, *piece, wrap=True)
    y = tall - 0.01
    m.lathe([(y + r * squash * f, max(0.003, r * g)) for f, g in ((1.0, 0.0), (0.92, 0.45), (0.65, 0.8), (0.3, 1.0), (0.0, 0.85))], 8, paint, 1)
    m.disc(y, r * 0.85, 8, paint, 1, up=-1)
    m.place = (base, o)


def mushrooms():
    m = prop("swamp/shrooms", 0.42, True, "swamp")
    for x, z, r, t in ((-0.17, -0.06, 0.06, 0.16), (-0.07, -0.12, 0.055, 0.2), (-0.1, 0.02, 0.06, 0.13), (0.12, 0.02, 0.06, 0.16), (0.2, 0.12, 0.05, 0.1)):
        cap(m, (x, 0, z), r, t, "swamp/shrooms", (9, 11, 16, 16))
    m = prop("swamp/shrooms_grey", 0.5, True, "swamp")
    for x, z, r, t in ((0.0, -0.08, 0.18, 0.22), (-0.14, 0.12, 0.1, 0.12), (0.14, 0.13, 0.07, 0.09)):
        cap(m, (x, 0, z), r, t, "swamp/shrooms_grey", (6, 3, 34, 22), 0.6)


def stumps():
    skin = Cut("swamp/stump", 22, 40, 42, 80, wrap=True)
    pale = Cut("forest/stump", 12, 26, 38, 60, wrap=True)
    for path, tall, r, H, bark, theme in (("swamp/stump", 2.0, 0.2, 1.55, skin, "swamp"), ("swamp/stump_low", 1.15, 0.24, 0.8, skin, "swamp"), ("forest/stump", 1.05, 0.2, 0.78, pale, "forest")):
        m = prop(path, tall, True, theme)
        lean = (-7 if path == "swamp/stump" else 3)
        m.place = turn(roll=-lean, at=(0, 0, 0))
        sides = 10
        m.lathe([(H, r), (H * 0.6, r * 1.02), (H * 0.25, r * 1.2), (0.0, r * 1.75)], sides, bark, 1)
        rng = np.random.default_rng(len(path))
        for k in range(sides):
            a, b, y = k / sides * math.tau, (k + 1) / sides * math.tau, rng.uniform(0.04, 0.26) * H ** 0.5
            at = lambda t, h, q: (math.sin(t) * q, h, math.cos(t) * q)
            m.quad(at(a, H + y, r * 1.02), at(b, H + y * 0.35, r * 1.02), at(b, H - 0.01, r), at(a, H - 0.01, r), bark, 0, at((a + b) / 2, 0.1, 1))
        m.lathe([(H, r * 0.96), (H - 0.3, r * 0.8)], sides, R.dark, 1, inward=True)
        m.disc(H - 0.3, r * 0.8, sides, R.dark, 1)
        m.place = turn()
        for k in range(6):
            a = k / 6 * math.tau + 0.4 * rng.random()
            q = r * 1.2
            stub(m, (math.sin(a) * q, 0.14, math.cos(a) * q), (math.sin(a) * (q + 0.24), -0.02, math.cos(a) * (q + 0.24)), 0.085, 0.03, bark, 5)
        if path == "swamp/stump":
            stub(m, (0.15, 0.7, 0), (0.45, 0.82, 0.05), 0.07, 0.055, bark, 5)
            stub(m, (0.45, 0.82, 0.05), (0.66, 0.2, 0.1), 0.055, 0.03, bark, 5)


def camp_of_the_swamp():
    m = prop("swamp/barrel", 0.9, True, "swamp")
    turned(m, [(y * 0.95, r) for y, r in STAVES], HOOPS, Lid("swamp/barrel", 25, 13, 13, 11))
    m = prop("swamp/crate", 1.0, True, "swamp")
    tones[R.WOOD] = "2b261c 3a3426 4d4535 615743 766a53 8b7e64 a09377 b6a98d"
    skin = Cut("swamp/crate", 13, 14, 46, 47)
    box(m, (0.74, 0.7, 0.7), (0, 0, 0), skin, top=R.boards)
    m.place = turn(roll=5)
    box(m, (0.13, 0.86, 0.06), (-0.2, 0, 0.38), Cut("swamp/crate", 11, 2, 20, 52))
    m = prop("swamp/cauldron", 1.1, True, "swamp")
    p = "swamp/cauldron"
    m.place = turn(at=(0, 0.26, 0))
    turned(m, [(0.62, 0.24), (0.56, 0.22), (0.48, 0.27), (0.3, 0.33), (0.12, 0.26), (0.02, 0.12)], Cut(p, 9, 14, 39, 36, sag=4, wrap=True), mouth=0.12)
    m.place = turn()
    tones[R.RUBBLE] = "28343a 35454c 42565e 516a72 648087 7d989c 99b0b0 b4c6c2"
    for k in range(9):
        a = k / 9 * math.tau
        if k not in (0, 1, 8):
            R.lump(m, (math.sin(a) * 0.34, -0.02, math.cos(a) * 0.34), 0.22, 90 + k)
    for x, yaw in ((-0.16, -12), (0.16, 10)):
        R.head(m, (x, 0, 0.3), yaw, size=1.35)


def moss(w, h, rng):
    return R.RUBBLE, R.mottle(w, h, 4, rng, 4)


BOG = "26302c 34423a 43564b 536a5c 667f6f 7d9484 97aa9a b2c1b0"


def ruins():
    p = "swamp/block_mossy"
    m = prop(p, 0.95, True, "swamp")
    tones[R.STONE] = BOG
    tones[R.RUBBLE], grass = MOSS, moss
    face = Cut(p, 4, 26, 27, 43)
    for x, z, y, s, yaw in ((-0.1, 0.16, 0, 0.46, 6), (0.14, -0.16, 0, 0.5, -8)):
        m.place = turn(yaw=yaw, at=(x, y, z))
        h = 0.36 if s < 0.5 else 0.56
        box(m, (s, h, 0.4), (0, 0, 0), face, top=grass)
        fringe(m, s, 0.4, h, Cut(p, 2, 15, 30, 27, holes=True))
    m = prop("swamp/rubble", 1.0, True, "swamp")
    p = "swamp/rubble"
    skin, pale = Cut(p, 2, 28, 23, 41), Cut(p, 10, 8, 22, 26, fit=True)
    for at, size, rot in (((-0.2, 0, 0.1), (0.42, 0.3, 0.36), (8, 0, 3)), ((0.24, 0, 0.14), (0.28, 0.36, 0.3), (-20, 0, -4)), ((0.12, 0, -0.22), (0.5, 0.32, 0.34), (14, 0, 0)), ((-0.08, 0.28, -0.08), (0.36, 0.42, 0.3), (24, 8, -28)), ((0.3, 0.3, -0.12), (0.3, 0.24, 0.26), (-30, 6, 10))):
        m.place = turn(*rot, at=at)
        box(m, size, (0, 0, 0), skin, top=pale)
    p = "swamp/wall_stub"
    m = prop(p, 1.5, False, "swamp")
    tones[R.STONE] = BOG
    s = 1.5 / 66
    for (x0, y0, x1, y1), z in (((0, 54, 98, 66), 0), ((13, 42, 94, 55), 0.02), ((19, 31, 86, 43), -0.02), ((32, 17, 81, 32), 0.01), ((44, 2, 64, 17), 0)):
        # Each course of the wall is one long block with the sprite's stones on both faces.
        x0, x1 = x0 + (2 if y0 < 50 else 0), x1
        box(m, ((x1 - x0) * s, (y1 - y0) * s, 0.44), (((x0 + x1) / 2 - 49) * s, (66 - y1) * s, z), Cut(p, x0, y0, x1, y1), Cut(p, 4, 55, 24, 66), R.stone, Cut(p, x0, y0, x1, y1))


def fringe(m, w, d, y, grass):
    """Grass that hangs over the top edges of a block."""
    x, z = w / 2 + 0.012, d / 2 + 0.012
    for a, b, n in (((-x, z), (x, z), (0, 0, 1)), ((x, -z), (-x, -z), (0, 0, -1)), ((x, z), (x, -z), (1, 0, 0)), ((-x, -z), (-x, z), (-1, 0, 0))):
        m.quad((a[0], y + 0.07, a[1]), (b[0], y + 0.07, b[1]), (b[0], y - 0.12, b[1]), (a[0], y - 0.12, a[1]), grass, 0, (n[0], 0.8, n[2]))


def poles():
    p = "swamp/skull_poles"
    m = prop(p, 1.1, True, "swamp")
    stick = Cut(p, 15, 44, 19, 68, wrap=True)
    for x, z, h, yaw in ((-0.16, 0.1, 0.72, 8), (0.18, -0.08, 0.98, -24)):
        m.place = turn(roll=3, at=(x, 0, z))
        m.lathe([(h + 0.08, 0.008), (h, 0.035), (0, 0.045)], 6, stick, 1)
        R.head(m, (x, h - 0.2, z + 0.02), yaw, size=1.45)
    p = "swamp/skeleton_pole"
    m = prop(p, 1.7, True, "swamp")
    m.lathe([(1.35, 0.045), (0, 0.06)], 6, Cut(p, 19, 42, 23, 76, wrap=True), 1)
    R.head(m, (0, 1.26, 0.03), 0, size=1.8)
    m.place = turn()
    for a, b, t in (((-0.36, 1.2, 0.03), (0.36, 1.2, 0.03), 0.04), ((-0.18, 0.98, 0.07), (0.16, 0.9, 0.07), 0.045), ((-0.16, 0.48, 0.07), (0.18, 0.56, 0.07), 0.045),
                    ((-0.34, 1.2, 0.05), (-0.36, 0.86, 0.09), 0.035), ((-0.36, 0.86, 0.09), (-0.34, 0.5, 0.12), 0.032), ((0.34, 1.2, 0.05), (0.36, 0.9, 0.09), 0.035), ((0.36, 0.9, 0.09), (0.2, 0.72, 0.16), 0.032)):
        R.bar(m, a, b, t, R.bone, 4)


def knight():
    """The drowned knight, both hands on a sword that stands on its point."""
    p = "swamp/statue_knight"
    m = prop(p, 2.6, False, "swamp")
    px = 0.0172
    face, top = Cut(p, 6, 138, 46, 147), R.stone
    tones[R.STONE] = "1f3a33 2b4a3f 38594a 466a56 567c64 68907a 7ca48c 94baa0"
    box(m, (0.74, 0.24, 0.7), (0, 0, 0), face, face, top)
    figure(m, p, px, 25.5, 129, 0.24, [
        ((12, 74, 24, 118), 1.0, 0.0), ((27, 74, 40, 118), 1.0, 0.0),
        ((11, 114, 24, 129), 1.9, 0.05), ((27, 114, 40, 129), 1.9, 0.05),
        ((11, 60, 40, 82), 0.72, 0.0), ((12, 22, 39, 68), 0.68, 0.0, (28, 62, 38, 72)),
        ((1, 27, 15, 47), 1.1, 0.0), ((36, 27, 50, 47), 1.1, 0.0),
        ((3, 42, 25, 61), 0.75, 0.13), ((26, 42, 48, 61), 0.75, 0.13),
        ((15, 0, 36, 31), 1.0, 0.0, (16, 1, 35, 16)), ((19, 49, 31, 61), 1.0, 0.24),
    ])
    R.bar(m, (0, 0.27, 0.26), (0, 1.32, 0.26), 0.075, Cut(p, 23, 72, 27, 126, turned=1), 1)


def build():
    knight(), spires(), crystals(), mine(), logs(), mushrooms(), stumps(), camp_of_the_swamp(), ruins(), poles()
