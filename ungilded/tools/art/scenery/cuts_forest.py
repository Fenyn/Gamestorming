"""The props of the forest rooms, the two buildings and the two painted openings."""
import math

import numpy as np

import draw_rooms as R
from cuts_cave import BROWN, stub
from room_cuts import Cut, ball, box, extrude, prop, tones, turn

SPLIT = "38262a 4c3634 644a40 7c5f4c 94765a ab8c69 c0a37e d4b996"
POST = "2c2320 3c2f2a 4e3d34 604b3e 735b4b 876d59 9b8069 b0957c"


def yard():
    p = "forest/axe_stump"
    m = prop(p, 1.25, True, "forest")
    bark = Cut(p, 14, 46, 38, 64, wrap=True)
    m.lathe([(0.44, 0.27), (0.3, 0.28), (0.12, 0.33), (0.0, 0.44)], 10, bark, 1)
    m.disc(0.44, 0.27, 10, R.cut, 1)
    for k in range(6):
        a = k / 6 * math.tau + 0.3
        stub(m, (math.sin(a) * 0.3, 0.13, math.cos(a) * 0.3), (math.sin(a) * 0.52, -0.02, math.cos(a) * 0.52), 0.09, 0.035, bark, 5)
    tones[R.WOOD] = POST
    R.bar(m, (-0.02, 0.6, 0.02), (0.36, 1.12, -0.06), 0.05, R.beam, 1)
    tones[R.IRON] = "39505a 4d6872 62808a 7b9aa4 95b3bc afcad1 c8dfe4 e2f2f4"
    m.place = turn(roll=-36, at=(0.0, 0.62, 0.02))
    box(m, (0.09, 0.2, 0.05), (0, -0.1, 0), steel)
    box(m, (0.16, 0.22, 0.03), (-0.1, -0.12, 0), steel)
    p = "forest/firewood"
    m = prop(p, 0.85, True, "forest")
    tones[R.BARK], tones[R.ENDS] = BROWN, SPLIT
    stack(m, (4, 3, 2), 0.088, 0.8, 1)
    m = prop("forest/log_stack", 0.95, False, "forest")
    tones[R.BARK], tones[R.ENDS] = SPLIT, SPLIT
    stack(m, (11, 10, 9, 6), 0.095, 0.95, 2)
    p = "forest/log_rack"
    m = prop(p, 1.2, False, "forest")
    tones[R.BARK] = "2a201e 382b27 483730 5a463b 6d5648 806757 947a68 aa8f7b"
    tones[R.ENDS] = SPLIT
    tones[R.WOOD] = POST
    stack(m, (11, 10, 11, 10), 0.09, 0.8, 3)
    for x in (-1.06, 1.06):
        for z, h in ((0.42, 0.86), (-0.42, 1.06)):
            R.bar(m, (x, 0, z), (x, h, z), 0.1, R.beam, 1)
    roof = Cut(p, 1, 8, 145, 46)
    a, b = np.array((0, 0.86, 0.58)), np.array((0, 1.12, -0.52))
    side = np.array((1.16, 0, 0))
    m.quad(b - side, b + side, a + side, a - side, roof, 0, (0, 1, 0.24))
    low = np.array((0, 0.07, 0))
    for p0, p1, n in ((a - side, a + side, (0, 0, 1)), (b + side, b - side, (0, 0, -1)), (a + side, b + side, (1, 0, 0)), (b - side, a - side, (-1, 0, 0))):
        m.quad(p0, p1, p1 - low, p0 - low, R.beam, 2, n)
    m.quad(a - side - low, a + side - low, b + side - low, b - side - low, R.boards, 2, (0, -1, 0))
    m = prop("forest/logs_upright", 0.95, True, "forest")
    tones[R.BARK], tones[R.ENDS] = SPLIT, SPLIT
    rng = np.random.default_rng(2)
    for k in range(8):
        a = k / 7 * math.tau
        r = 0.0 if k == 7 else 0.2
        h = rng.uniform(0.62, 0.84)
        m.place = turn(yaw=math.degrees(a), pitch=0 if k == 7 else -5, at=(math.sin(a) * r, 0, math.cos(a) * r))
        m.lathe([(h, 0.1), (0, 0.105)], 6, R.bark, k % 2, smooth=False)
        m.disc(h, 0.1, 6, R.cut, k % 3)


def steel(w, h, rng):
    s = R.mottle(w, h, 4.5, rng, 4)
    R.rim(s)
    return R.IRON, s


def stack(m, rows, r, L, seed):
    k = seed
    for row, count in enumerate(rows):
        for i in range(count):
            R.log(m, (i - (count - 1) / 2) * r * 2.02, r + row * r * 1.74, r, L + 0.05 * ((row * 3 + i * 2) % 3 - 1), k, None)
            k += 1
    m.place = turn()


def ruins():
    p = "forest/column"
    m = prop(p, 2.3, False, "forest")
    turn_eight = math.tau / 16
    shaft = Cut(p, 6, 38, 29, 104, wrap=True)
    foot, head = Cut(p, 3, 108, 33, 126, wrap=True), Cut(p, 5, 22, 31, 36, wrap=True)
    top = Cut(p, 6, 2, 30, 20)
    m.lathe([(2.02, 0.235), (0.26, 0.25)], 8, shaft, 1, smooth=False, spin=turn_eight)
    m.lathe([(0.3, 0.32), (0.22, 0.36), (0, 0.36)], 8, foot, 1, smooth=False, spin=turn_eight)
    m.disc(0.3, 0.32, 8, top, 1, spin=turn_eight)
    m.lathe([(2.22, 0.29), (2.06, 0.29), (2.0, 0.24)], 8, head, 1, smooth=False, spin=turn_eight)
    m.disc(2.22, 0.29, 8, top, 1, spin=turn_eight)
    p = "forest/column_broken"
    m = prop(p, 1.55, True, "forest")
    m.lathe([(0.3, 0.32), (0.22, 0.36), (0, 0.36)], 8, foot, 1, smooth=False, spin=turn_eight)
    m.disc(0.3, 0.32, 8, top, 1, spin=turn_eight)
    jag = [1.36, 1.3, 1.12, 1.0, 0.94, 1.04, 1.18, 1.32]
    pt = lambda i, y, r: np.array((-math.sin(i / 8 * math.tau + turn_eight) * r, y, -math.cos(i / 8 * math.tau + turn_eight) * r))
    side = Cut(p, 5, 30, 32, 88, wrap=True)
    from room_cuts import patch
    spot = patch(side, 1, 1, 0)
    for i in range(8):
        j = (i + 1) % 8
        c = [pt(i, jag[i], 0.24), pt(i + 1, jag[j], 0.24), pt(i + 1, 0.26, 0.25), pt(i, 0.26, 0.25)]
        uv = [(i / 8, 1 - jag[i] / 1.4), ((i + 1) / 8, 1 - jag[j] / 1.4), ((i + 1) / 8, 0.85), (i / 8, 0.85)]
        for t in ((0, 1, 2), (0, 2, 3)):
            m.tri([c[u] for u in t], [uv[u] for u in t], spot, [pt(i + 0.5, 0, 1)] * 3)
    m.disc(1.14, 0.24, 8, Cut(p, 7, 3, 31, 22), 1, wobble=[y - 1.14 for y in jag], spin=turn_eight)


GRASSY = "2f3420 414628 545832 666a3d 787b49 8a8c56 9d9e66 b1b17a"


def mound(m, turf, z=0.2, seed=1):
    """The heap of earth in front of a stone."""
    rng = np.random.default_rng(seed)
    lift = rng.uniform(0.85, 1.12, (7, 7))

    def point(u, v):
        x, q = u * 2 - 1, v * 2 - 1
        k = max(abs(x), abs(q)) / max(1e-6, math.hypot(x, q))
        r = max(abs(x), abs(q))
        return (x * k * 0.26 * 1.1, 0.15 * (1 - r ** 2.4) * lift[round(v * 6)][round(u * 6)] - 0.01, z + q * k * 0.38)
    m.sheet(6, 6, point, turf, 1)


def graves():
    p = "forest/headstone"
    m = prop(p, 1.05, False, "forest")
    face = Cut(p, 3, 3, 25, 26)
    edge = Cut(p, 4, 0, 24, 3)
    side = Cut(p, 3, 6, 8, 24)
    box(m, (0.48, 0.62, 0.13), (0, -0.02, -0.22), face, side, edge, face)
    mound(m, Cut(p, 4, 32, 24, 48, fit=True))
    p = "forest/headstone_low"
    m = prop(p, 0.62, False, "forest")
    box(m, (0.5, 0.5, 0.14), (0, -0.02, 0), Cut(p, 1, 3, 24, 27), Cut(p, 1, 5, 6, 24), Cut(p, 2, 0, 23, 3), Cut(p, 1, 3, 24, 27))
    for path, tall, turf in (("forest/grave_cross", 1.25, (4, 28, 26, 40)), ("forest/grave_cross_tied", 1.2, (4, 40, 26, 58))):
        m = prop(path, tall, False, "forest")
        tones[R.WOOD] = POST
        m.place = turn(roll=2)
        R.bar(m, (0, -0.02, -0.22), (0, 0.92, -0.22), 0.09, R.beam, 1)
        R.bar(m, (-0.31, 0.62, -0.18), (0.31, 0.64, -0.18), 0.09, R.beam, 1)
        m.place = turn()
        mound(m, Cut(path, *turf, fit=True))
        if path.endswith("tied"):
            tones[R.WOOD] = "5a4c36 77664a 94805e ab9672 bfab86 d1be9a e0cfae eedfc4"
            for s in (1, -1):
                R.bar(m, (-0.07, 0.63 - 0.07 * s, -0.125), (0.07, 0.63 + 0.07 * s, -0.125), 0.025, R.beam, 1)
        else:
            blooms = Cut(path, 1, 41, 31, 62, holes=True)
            for y, dx in ((0.17, 0.0), (0.12, 0.05)):
                m.quad((-0.3 + dx, y, -0.05), (0.3 + dx, y, -0.05), (0.3 + dx, y - 0.08, 0.5), (-0.3 + dx, y - 0.08, 0.5), blooms, 0, (0, 1, 0.1))


ROOF = 0.72        # the thatch faces the sky, so its painted light is taken down


def cottage(path, tall, theme, wall, peak, eave, tiles, deep, ledge, rise, thick, gable_x=None, wood=None):
    """A small house with its gable to the front. `wall` is the front's piece of the sprite; rows `peak` and `eave` are where its
    slopes meet and end. The front stands where the sprite stood and the house runs back from there."""
    from room_cuts import patch, sprite
    m = prop(path, tall, False, theme)
    px = tall / sprite(path).shape[0]
    x0, y0, x1, y1 = wall
    mid = (x0 + x1) / 2 if gable_x is None else gable_x
    P = lambda x, y, z: np.array(((x - mid) * px, (y1 - y) * px, z))
    front, back = 0.35, 0.35 - deep
    face = patch(Cut(path, *wall, holes=True), 1, 1, 0)
    shape = [(x0, y1), (x0, eave), (mid, peak), (x1, eave), (x1, y1)]
    uv = lambda q: ((q[0] - x0) / (x1 - x0), (q[1] - y0) / (y1 - y0))
    for z, n in ((front, (0, 0, 1)), (back, (0, 0, -1))):
        for k in range(1, 4):
            t = (shape[0], shape[k], shape[k + 1])
            m.tri([P(*q, z) for q in t], [uv(q) for q in t], face, [n] * 3)
    w = (x1 - x0) / 2 * px
    H = (y1 - eave) * px
    side = Cut(path, *wood, fit=True) if wood else Cut(path, x0 + 3, y1 - int((y1 - eave) * 0.9), x0 + 3 + int((mid - x0) * 0.42), y1 - 2, fit=True)
    for s in (-1, 1):
        sx = (x0 if s < 0 else x1) - mid
        m.quad((sx * px, H, back), (sx * px, H, front), (sx * px, -0.02, front), (sx * px, -0.02, back), side, 1, (s, 0, 0))
    top = (y1 - peak) * px + rise
    slope = (top - rise - H) / w
    reach = w + ledge
    low = top - reach * slope
    z0, z1 = front + ledge * 0.8, back - ledge * 0.6
    if callable(tiles):
        tones[R.WOOD], tones[R.BARK] = THATCH, THATCH_MOSS
        skin, under, edge = tiles, R.inside, thatch_hem
    elif tiles:
        skin, under, edge = Cut(path, *tiles, fit=True, gain=ROOF), Cut(path, *tiles, fit=True, gain=0.4), Cut(path, *tiles, fit=True, gain=0.6)
    else:
        tones[R.STONE] = SLATE
        skin, under, edge = slates, R.inside, R.beam
        tones[R.WOOD] = SLATE
    n_side = lambda s: (s * slope, 1, 0)
    for s in (-1, 1):
        a, b = np.array((0, top, z0)), np.array((s * reach, low, z0))
        c, d = np.array((s * reach, low, z1)), np.array((0, top, z1))
        slope_quad(m, a, b, c, d, skin, n_side(s))
        t = np.array((0, thick, 0))
        slope_quad(m, a - t, b - t, c - t, d - t, under, (-s * slope, -1, 0))
        for p, q, n in ((a, b, (0, 0, 1)), (d, c, (0, 0, -1)), (b, c, (s, 0, 0))):
            m.quad(p, q, q - t, p - t, edge, 3, n)
    return m, px, P, (top, low, reach, z0, z1, H, w, front, back)


SLATE = "1f2a30 2f3d42 42545a 566a6e 6a7f80 7f9592 96aaa4 afc0b8"


def slates(w, h, rng):
    """Rows of slates down a roof, each row half a slate along from the last."""
    s = np.zeros((h, w))
    for row, y in enumerate(range(0, h, 10)):
        for x in range(-5 * (row % 2), w, 11):
            a, b = max(0, x), min(w, x + 11)
            tone = 4 + rng.choice([-1, -0.4, 0, 0.4, 0.9])
            s[y:y + 10, a:b] = tone
            s[y:y + 2, a:b] -= 1
            s[min(h - 1, y + 8), a:b] = tone + 1.4
            s[min(h - 1, y + 9), a:b] = 0.8
            s[y:y + 10, a:min(b, a + 1)] = 1.4
    return R.STONE, s


THATCH = "1c190f 2b2616 3d3520 51472b 655937 786b45 8a7d54 9d9068"
THATCH_MOSS = "18220f 233117 314221 41552b 516836 637b42 779050 8ea564"


def thatch(w, h, rng):
    """Old reed thatch: straws that run down the roof in ragged layers, with moss grown in patches."""
    ys, xs = np.mgrid[0:h, 0:w]
    straw = np.repeat(rng.normal(0, 0.75, (h // 7 + 2, w)), 7, 0)[:h]
    s = 3.6 + straw + rng.normal(0, 0.25, (h, w))
    ragged = np.repeat(rng.integers(0, 6, w // 2 + 1), 2)[:w]
    down = (ys + ragged[None, :]) % 19
    s = np.where(down < 2, s - 2.4, np.where(down > 15, s + 0.9, s))
    moss = sum(np.exp(-(((xs - rng.uniform(0, w)) / rng.uniform(6, 15)) ** 2 + ((ys - rng.uniform(0, h)) / rng.uniform(4, 10)) ** 2)) for _ in range(max(2, w * h // 700)))
    return np.where(moss + rng.normal(0, 0.12, (h, w)) > 0.62, R.BARK, R.WOOD), np.clip(s, 0, 7)


def thatch_hem(w, h, rng):
    """The cut end of the thatch, its straws hanging to uneven lengths."""
    ramp, s = thatch(w, h, rng)
    long = h - np.repeat(rng.integers(0, max(1, h // 2), w // 2 + 1), 2)[:w]
    return ramp, np.where(np.arange(h)[:, None] >= long[None, :], -9, s - 0.8)


def slope_quad(m, a, b, c, d, paint, n):
    """One slope of a roof: the picture's rows run down the slope from the ridge (a, d) to the eave (b, c)."""
    m.quad(d, a, b, c, paint, 0, n)


def buildings():
    p = "forest/mausoleum"
    m, px, P, (top, low, reach, z0, z1, H, w, front, back) = cottage(p, 5.2, "forest", (26, 112, 196, 250), 114, 199, None, 2.7, 0.32, 0.1, 0.12)
    ridge = Cut(p, 107, 4, 115, 100, turned=1, fit=True)
    R.bar(m, (0, top + 0.02, z0 + 0.02), (0, top + 0.02, z1 - 0.02), 0.16, ridge, 1)
    for x in (75, 146):                 # the frame of the door stands out a little
        R.bar(m, P(x, 250, front + 0.03), P(x, 160, front + 0.03), 0.09, Cut(p, 74, 170, 78, 246, turned=1), 1)
    p = "swamp/house"
    m, px, P, (top, low, reach, z0, z1, H, w, front, back) = cottage(p, 6.2, "swamp", (24, 164, 222, 336), 168, 262, thatch, 2.8, 0.42, 0.18, 0.16, gable_x=121, wood=(44, 268, 84, 312))
    moss = thatch_hem
    drop = 0.42
    for s in (-1, 1):
        # The thatch hangs over the eaves and along both gables.
        m.quad((s * reach, low + 0.02, z0), (s * reach, low + 0.02, z1), (s * (reach + 0.03), low - drop, z1), (s * (reach + 0.03), low - drop, z0), thatch_hem, 0, (s, 0.6, 0))
        for z, n in ((z0 + 0.01, 1), (z1 - 0.01, -1)):
            m.quad((0, top, z), (s * reach, low, z), (s * reach, low - drop * 0.9, z), (0, top - drop * 0.9, z), moss, 0, (0, 0.6, n))
    for k in range(9):
        z = z0 - 0.1 + (z1 - z0 + 0.2) * k / 8
        ball(m, (0, top + 0.02, z), 0.26 + 0.03 * (k % 3), thatch, 8, 0.7)
    root = Cut("swamp/stump", 22, 40, 42, 80, wrap=True)
    for a, b, r in (((96, 292), (62, 338), 0.14), ((96, 300), (86, 342), 0.13), ((160, 292), (196, 338), 0.14), ((160, 300), (172, 342), 0.13)):
        stub(m, P(*a, front - 0.02), P(b[0], b[1] - 2, front + 0.34), r, r * 0.45, root, 6)
    trunk = Cut(p, 82, 256, 94, 300, wrap=True)
    stub(m, P(88, 318, front + 0.1), P(94, 246, front + 0.06), 0.2, 0.15, trunk, 7)
    stub(m, P(94, 248, front + 0.06), P(128, 222, front + 0.05), 0.15, 0.09, trunk, 7)


def openings():
    """The mouth of the cave and the gate of the pyramid: the painted wall cut out and given depth. The looks of the two rooms
    stand them in place of the picture. The origin is the middle of the picture."""
    m = prop("cave/mouth_arch", 5.0, False, "openings")
    extrude(m, "cave/mouth_arch", (0, 0, 720, 240), 5.0 / 240, 0.5, (0, 0, 0.27), 360, 120, fade=True)
    m = prop("tomb/gate_arch", 200 * 5.0 / 240, False, "openings")
    extrude(m, "tomb/gate_arch", (0, 0, 672, 200), 5.0 / 240, 0.7, (0, 0, 0.37), 336, 100, fade=True)


def build():
    yard(), ruins(), graves(), buildings(), openings()
