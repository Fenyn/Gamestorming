"""What the motions share: arms that keep two bone lengths, and the first weapons. A weapon is a layer of its own, drawn along x from the hand that leads.
A pose may bring the elbow toward the viewer ('ne'), which only shortens what is seen. The script stops if a bone gets longer."""
import fight5 as F5
from fight5 import *
import plug5
from colours5 import table as colours
NEAR, FAR = (10., 11.4), (9.6, 10.8)
LEG = (10.3, 10.3)


def bones(sh, hand, lens, side, el=None, what=''):
    """Elbow and hand. Without a given elbow the arm lies flat to the viewer."""
    d = np.hypot(*(hand - sh)); assert d <= sum(lens), f'{what}: hand {d:.1f} away, arm {sum(lens):.1f}'
    if el is None: return np.asarray(ik(sh, hand, *lens, side)[0])
    a, b = np.hypot(*(el - sh)), np.hypot(*(hand - el)); assert a <= lens[0] + .05 and b <= lens[1] + .05, f'{what}: bones {a:.1f} {b:.1f}'; return el


def limb(f, sh, hand, far, el):
    a, b = np.hypot(*(el - sh)), np.hypot(*(hand - el)); u, w = el - sh, hand - sh; s = 1 if min((1, -1), key=lambda s: np.hypot(*(np.asarray(ik(sh, hand, a, b, s)[0]) - el))) == 1 else -1
    heroes.arm(f, sh, hand, far, s, 'stl', not far, (a, b))


# ---- weapons: along x from the near hand, the edge on +y, the side that leads a downward swing
def cells(f):
    o = np.zeros((H, W), np.uint8); c = f.flat()
    for j in np.unique(c[c > 0]): o[c == j] = FAM[raster.NAMES[j]]
    return o


def haft(f, G, x0, x1, w=1.15, dark=0):
    f.put(poly([G(x0, -w), G(x1, -w), G(x1, w), G(x0, w)]) | line(G(x0, 0), G(x1, 0)), f'lth{1 + dark}'); up = -1 if math.cos(math.radians(G.a)) >= 0 else 1; f.tone(line(G(x0, .7 * up), G(x1, .7 * up)), f'lth{dark}')


class At:
    def __init__(s, o, a): s.o, s.a = o, a
    def __call__(s, x, y): return s.o + rot(v(x, y), s.a)


def longsword(f, G): heroes.blade(f, G.o, G.a, 'w', 30, 1.55, 3.4, 5)
def dagger(f, G): heroes.blade(f, G.o, G.a, 'w', 16, 1.2, 2.4, 3.4)
def rapier(f, G):
    heroes.blade(f, G.o, G.a, 'w', 36, .75, 1.2, 4.6); f.put(blob([G(2, -3), G(4.6, -2.4), G(5.4, 0), G(4.6, 2.4), G(2, 3), G(2.6, 0)]), 'gld1'); f.tone(line(G(2.4, -2.8), G(4.8, -1)), 'gld0'); f.put(line(G(2, 3), G(-2.6, 3.2)) | line(G(-2.6, 3.2), G(-4.4, 1)), 'gld1')
def mace(f, G):
    f.layer('w'); haft(f, G, -5, 19); f.put(poly([G(-6, -1.6), G(-4, -1.6), G(-4, 1.6), G(-6, 1.6)]), 'stl2')
    f.put(poly([G(17, -1.8), G(18.6, -4.2), G(23, -4.4), G(26, -1.8), G(27.4, 0), G(26, 1.8), G(23, 4.4), G(18.6, 4.2), G(17, 1.8)]), 'stl1')
    up = 1 if math.cos(math.radians(G.a)) >= 0 else -1; f.tone(poly([G(16, 1.6 * up), G(28, 1.6 * up), G(28, 6 * up), G(16, 6 * up)]), 'stl2'); f.tone(poly([G(18, -2.2 * up), G(26, -2.2 * up), G(26, -6 * up), G(18, -6 * up)]), 'stl0'); f.tone(line(G(18.4, -.4 * up), G(26, -.4 * up)), 'stl3')
def greatsword(f, G):
    heroes.blade(f, G.o, G.a, 'w', 43, 2.15, 5.2, 13); m = poly([G(-12, -.9), G(2, -.9), G(2, .9), G(-12, .9)]) & (f.a == 0) | line(G(-11.4, 0), G(1.6, 0)); f.put(m, 'lth3')
def bow(half, thick, belly):
    def draw(f, G, r):
        hn, hf, t = r['hn'], r['hf'], r['draw']; f.layer('w'); L = half * (1 - .07 * t); D = belly + half * .2 * t; pts = [G(-D * abs(s) ** 1.8 + (1.6 if abs(s) > .93 and half > 20 else 0), L * s) for s in np.linspace(-1, 1, 19)]
        for i, (a, b) in enumerate(zip(pts, pts[1:])):
            w = thick * (1 - abs(i - 8.5) / 14); u = (b - a) / np.hypot(*(b - a)); n = v(-u[1], u[0]); f.put(poly([a - n * w, b - n * w, b + n * w, a + n * w]) | line(a, b), 'lth1')
        for a, b in zip(pts, pts[1:]): f.tone(line(a - v(.6, .4), b - v(.6, .4)), 'lth0')
        f.put(poly([G(-1.3, -3), G(1.3, -3), G(1.3, 3), G(-1.3, 3)]), 'lth3'); m = hn + v(1.4, 0) if t else None
        s = Frame(); s.layer('s')
        if t: s.put(line(pts[0], m) | line(pts[-1], m), 'stl1'); d = (hf - m) / np.hypot(*(hf - m)); q = hf + d * 5.4 + v(0, -1.2); s.put(line(m, q), 'brn0'); s.put(poly([q + rot(v(4, 0), math.degrees(math.atan2(d[1], d[0]))), q + v(-d[1], d[0]) * 1.6, q - v(-d[1], d[0]) * 1.6]), 'stl0')
        else: s.put(line(pts[0], pts[-1]), 'stl1')
        if r.get('shot'):
            q = G(20, -1.2); e = G(9, -1.2); s.put(line(e, q), 'brn0'); s.put(poly([G(24.4, -1.2), G(20.4, -2.8), G(20.4, .4)]), 'stl0'); s.put(line(G(8, -2.4), G(11, -2.4)) | line(G(8, 0), G(11, 0)), 'fx0')
        s.keep |= s.a > 0; f.layers += s.layers; f.keep |= s.keep
    return draw
def streaks(f, r, L):
    t = r['hn'] + rot(v(L, 0), r['a']); f.layer('s'); u = rot(v(1, 0), r['a']); q = v(-u[1], u[0])
    for s in (-4, 4): f.put(line(t - u * (L * .75) + q * s, t - u * 5 + q * s * .5), 'fx1')
    f.keep |= f.a > 0; return cells(f)


def big(a):
    """The largest joined piece."""
    m = a > 0; best = np.zeros_like(m); left = m.copy()
    while left.any():
        c = np.zeros_like(m); c[tuple(np.argwhere(left)[0])] = True
        while True:
            g = c.copy()
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1): g |= shift(c, dx, dy) & m
            if (g == c).all(): break
            c = g
        left &= ~c; best = c if c.sum() > best.sum() else best
    return np.where(best, a, 0)


def shield(r):
    f = Frame(); dx, dy = int(round(r['hf'][0] - 14.5)), int(round(r['hf'][1] + 29.5))
    for n in ('rear', 'front'): f.img('s', heroes.L('player', f'arm_far__guard__off_shield_heater_{n}'), dx, dy)
    o = np.zeros((H, W), np.uint8)
    for _, a in f.layers:
        for j in np.unique(a[a > 0]): k = FAM.get(raster.NAMES[j]); o[a == j] = k or 41
    return o
