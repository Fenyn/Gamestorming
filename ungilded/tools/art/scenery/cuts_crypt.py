"""The crypt and sewer props that draw_rooms.py does not cover."""
import math

import numpy as np

import draw_rooms as R
from room_cuts import Cut, Lid, box, prop, puff, turn, turned

BONES = "3a322c 554a40 77695a 94836e b09c82 c9b697 e0cfae f5e6c4"
GREY_ROCK = "26292a 363a39 474b48 585c57 6a6e67 7d8078 93958b aaaba0"
ROCK_GREEN = "1b231e 26332d 303f36 394a43 45574e 50645a 5f766b 6f867a"


def bone_heaps():
    for seed, (name, wide) in enumerate((("a", 0.36), ("b", 0.35), ("c", 0.33))):
        m = prop(f"crypt/bone_heap_{name}", 0.55, True, "crypt")
        R_bones(m, wide, 30 + seed, f"crypt/bone_heap_{name}")


def bone_mounds():
    """The waist-high piles: more skulls of the usual size, where the flat picture was only blown up."""
    from room_cuts import tones
    for seed, name in enumerate("abc"):
        path = f"crypt/bone_mound_{name}"
        m = prop(path, 1.5, True, "crypt")
        tones[R.BONE] = BONES
        rng = np.random.default_rng(50 + seed)
        wide, tall = 0.86, 0.72
        lift = rng.uniform(0.85, 1.1, (9, 9))

        def rise(r):
            return tall * (1 - min(1, r) ** 1.7)

        def point(u, v):
            x, z = u * 2 - 1, v * 2 - 1
            k = max(abs(x), abs(z)) / max(1e-6, math.hypot(x, z))
            x, z = x * k, z * k
            r = math.hypot(x, z)
            return (x * wide, rise(r) * lift[round(v * 8)][round(u * 8)] - 0.04, z * wide * 0.9)
        m.sheet(8, 8, point, Cut(path, 10, 8, 60, 40, fit=True, gain=0.55))
        spots = 46
        for k in range(spots):
            r = math.sqrt((k + 0.5) / spots) * 0.96
            a = k * 2.39996 + rng.uniform(-0.25, 0.25)
            x, z = math.cos(a) * wide * r, math.sin(a) * wide * r * 0.9
            R.head(m, (x, rise(r) - 0.03, z), math.degrees(math.atan2(x, z)) + rng.uniform(-45, 45), rng.uniform(-10, 20), rng.uniform(-30, 30), rng.uniform(0.95, 1.15))
        R_place(m)
        for k in range(26):
            a, b = rng.uniform(0, math.tau), rng.uniform(0, math.tau)
            r = rng.uniform(0.15, 0.92)
            at = np.array((math.cos(a) * wide * r, rise(r) + 0.07, math.sin(a) * wide * r * 0.9))
            d = np.array((math.cos(b), rng.uniform(-0.3, 0.4), math.sin(b))) * 0.13
            R.bar(m, at - d, at + d, 0.03, R.bone, 4)


def R_bones(m, wide, seed, path):
    from room_cuts import tones
    tones[R.BONE] = BONES
    rng = np.random.default_rng(seed)
    lift = rng.uniform(0.85, 1.12, (9, 9))

    def point(u, v):
        x, z = u * 2 - 1, v * 2 - 1
        k = max(abs(x), abs(z)) / max(1e-6, math.hypot(x, z))
        x, z = x * k, z * k
        r = math.hypot(x, z)
        return (x * wide, 0.25 * (1 - r ** 2.2) * lift[round(v * 8)][round(u * 8)] - 0.01, z * wide * 0.85)
    m.sheet(8, 8, point, Cut(path, 10, 8, 60, 40, fit=True))
    for k in range(9):
        a = k / 9 * math.tau + rng.uniform(-0.2, 0.2)
        r = 0.8 if k % 3 else 0.45
        x, z = math.cos(a) * wide * r, math.sin(a) * wide * r * 0.85
        R.head(m, (x, 0.25 * (1 - r ** 2.2) - 0.03, z), math.degrees(math.atan2(x, z)) + rng.uniform(-40, 40), rng.uniform(-10, 14), rng.uniform(-25, 25), 0.92)
    R_place(m)
    for k in range(8):
        a, b = rng.uniform(0, math.tau), rng.uniform(0, math.tau)
        r = rng.uniform(0.35, 0.8)
        at = np.array((math.cos(a) * wide * r, 0.25 * (1 - r ** 2.2) + 0.03, math.sin(a) * wide * r * 0.85))
        d = np.array((math.cos(b), rng.uniform(-0.15, 0.5), math.sin(b))) * 0.1
        R.bar(m, at - d, at + d, 0.026, R.bone, 4)


def R_place(m, *a, **k):
    m.place = turn(*a, **k)


def bone_shelf():
    p = "crypt/bone_shelf"
    m = prop(p, 1.7, False, "crypt")
    plain = Cut(p, 0, 0, 50, 33, fit=True)
    box(m, (0.78, 1.36, 0.52), (0, 0, 0), Cut(p, 0, 34, 50, 121), plain, Cut(p, 0, 0, 50, 33))
    for x, row, yaw in ((24, 50, 14), (19, 75, -16), (22, 99, 12)):
        R.head(m, ((x - 25) / 64, (121 - row) / 64 - 0.085, 0.22), yaw, size=1.05)


def coffin_great():
    p = "crypt/coffin_great"
    m = prop(p, 1.05, False, "crypt")
    side = Cut(p, 3, 26, 40, 45)
    box(m, (1.8, 0.48, 0.72), (0, 0, 0), Cut(p, 3, 26, 95, 45), side, back=Cut(p, 3, 26, 95, 45))
    edge = Cut(p, 1, 20, 97, 25)
    box(m, (1.94, 0.12, 0.86), (0, 0.47, 0), edge, edge, Cut(p, 1, 1, 97, 21))


BARREL = "rooms/barrel"
HOOPS = Cut(BARREL, 5, 18, 37, 44, sag=9, wrap=True)
LID = Lid(BARREL, 21, 14, 16, 12)
STAVES = [(0.78, 0.25), (0.6, 0.3), (0.36, 0.312), (0.16, 0.295), (0.0, 0.25)]


def barrels():
    turned(prop(BARREL, 1.0, True, "sewer"), STAVES, HOOPS, LID)
    m = prop("rooms/barrel_broken", 0.8, True, "sewer")
    broken = Cut("rooms/barrel_broken", 5, 20, 37, 39, sag=9, wrap=True)
    turned(m, [(0.42, 0.31), (0.3, 0.315), (0.14, 0.295), (0.0, 0.25)], broken, mouth=0.34)
    rng = np.random.default_rng(4)
    plank = Cut("rooms/barrel_broken", 14, 24, 19, 38)
    for k in range(13):
        a, b, y = k / 13 * math.tau, (k + 0.94) / 13 * math.tau, rng.uniform(0.02, 0.24)
        at = lambda t, h, r: (math.sin(t) * r, h, math.cos(t) * r)
        m.quad(at(a, 0.42 + y, 0.3), at(b, 0.42 + y * rng.uniform(0.6, 1.2), 0.3), at(b, 0.41, 0.312), at(a, 0.41, 0.312), plank, 0, at((a + b) / 2, 0.1, 1))
    m = prop("rooms/barrel_stack", 1.15, False, "sewer")
    for k, (x, y) in enumerate(((-0.62, 0.3), (0, 0.3), (0.62, 0.3), (-0.31, 0.83), (0.31, 0.83))):
        m.place = turn(pitch=90, roll=k * 40, at=(x, y, -0.36))
        spin = [(0.74, 0.245), (0.55, 0.29), (0.37, 0.3), (0.19, 0.29), (0.0, 0.245)]
        m.place = turn(pitch=90, at=(x, y, -0.36))
        turned(m, spin, HOOPS, LID, spin=k * 1.1)
        m.disc(0, 0.245, 12, LID, 1, up=-1)


CRATE = "rooms/crate"
FRONT, TOP = Cut(CRATE, 0, 23, 45, 54), Cut(CRATE, 0, 0, 45, 23)


def crates():
    m = prop(CRATE, 1.0, True, "sewer")
    box(m, (0.78, 0.66, 0.74), (0, 0, 0), FRONT, top=TOP)
    m = prop("rooms/crate_turned", 1.15, True, "sewer")
    box(m, (0.8, 0.8, 0.8), (0, 0, 0), FRONT, top=TOP)
    for s in (1, -1):
        for a, b in (((-0.33, 0.08, 0.405 * s), (0.33, 0.7, 0.405 * s)), ((0.405 * s, 0.08, 0.33), (0.405 * s, 0.7, -0.33))):
            R.bar(m, a, b, 0.05, Cut(CRATE, 2, 24, 43, 29), 1)
    m = prop("rooms/refuse_crate", 0.95, False, "sewer")
    m.place = turn(yaw=6, at=(0, 0, -0.04))
    box(m, (0.56, 0.46, 0.48), (0, 0, 0), FRONT, top=Cut("rooms/refuse_crate", 31, 19, 43, 32, fit=True))
    beam = Cut("rooms/refuse_crate", 45, 2, 53, 60, turned=1)
    m.place = turn()
    R.bar(m, (0.1, -0.02, 0.36), (0.06, 0.92, 0.06), 0.09, beam, 1)
    R.bar(m, (-0.56, 0.0, 0.3), (-0.24, 0.66, -0.02), 0.085, beam, 1)
    R.bar(m, (0.5, 0.0, -0.3), (0.2, 0.66, -0.1), 0.08, beam, 1)
    from room_cuts import tones
    tones[R.RUBBLE] = GREY_ROCK
    for k, (x, z, s) in enumerate(((-0.46, 0.0, 0.24), (-0.34, 0.26, 0.2), (0.46, 0.0, 0.26), (0.38, 0.26, 0.2), (0.6, 0.2, 0.1), (-0.5, 0.4, 0.09), (-0.56, -0.2, 0.18), (0.5, -0.22, 0.18))):
        R.lump(m, (x, -0.02, z), s, 40 + k, R.chunk, 0.09, 0.4)


def sacks():
    p = "rooms/sacks"
    m = prop(p, 0.62, True, "sewer")
    big, small = (49, 9, 75, 31), (75, 12, 98, 31)
    for k, (x, z, b, s) in enumerate(((-0.3, -0.06, big, 1.0), (0.02, -0.16, big, 1.12), (0.34, -0.04, small, 1.05), (-0.08, 0.2, small, 1.0), (0.22, 0.24, big, 0.85))):
        m.place = turn(yaw=k * 67, at=(x, 0, z))
        puff(m, p, 0.0148 * s, 0.92, box=b, mid=(b[0] + b[2]) / 2, ground=b[3], step=5, sides=5, caps=(0, 0), top=R.dark)
    m = prop("rooms/sack_split", 0.42, True, "sewer")
    puff(m, "rooms/sack_split", 0.0145, 0.8, along="x", mid=18, ground=25, step=5, sides=5)
    m = prop("sewer/stones", 0.36, True, "sewer")
    from room_cuts import tones
    tones[R.RUBBLE] = GREY_ROCK
    for k, (x, z, s) in enumerate(((0.05, -0.12, 0.2), (-0.13, 0.08, 0.17), (0.16, 0.12, 0.07))):
        R.lump(m, (x, -0.02, z), s, 60 + k, R.chunk, 0.09, 0.4)


def build():
    bone_heaps(), bone_mounds(), bone_shelf(), coffin_great(), barrels(), crates(), sacks()
