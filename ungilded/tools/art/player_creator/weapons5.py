"""The weapons as layers of their own, one picture for each of the 49 fight pictures of a motion. table: weapon drawing -> (motion, drawer, reach).
All are drawn along x from the leading hand, the edge on +y. floor() lays one on the ground."""
from arms5 import *

Z = np.zeros((H, W), np.uint8)
def up_(G): return 1 if math.cos(math.radians(G.a)) >= 0 else -1      # +1: the edge side is the lower, shaded one
def P_(G, *q): return [G(x, y) for x, y in q]
def head_(f, G, pts, col='stl1'): f.put(poly(P_(G, *pts)), col)
def shade(f, G, pts): f.tone(poly(P_(G, *pts)), 'stl2')
def rim(f, G, *q, c='stl0'):
    for a, b in zip(q, q[1:]): f.put(line(G(*a), G(*b)), c)
def bar(f, G, x0, x1, w, c0, c1):
    """A round bar: light on the upper side, dark under it."""
    u = up_(G); f.put(poly(P_(G, (x0, -w), (x1, -w), (x1, w), (x0, w))) | line(G(x0, 0), G(x1, 0)), c0); f.tone(poly(P_(G, (x0, .25 * u), (x1, .25 * u), (x1, 9 * u), (x0, 9 * u))), c1)


def curved(L, w, bend_, guard=3, pommel=4.4, belly=0.):
    """A one-edged blade whose tip bends back from the edge."""
    def d(f, G):
        f.layer('w'); n = 9; T = np.linspace(0, 1, n); c = lambda t: v(3 + (L - 3) * t, -bend_ * t * t + bend_ * .25 * t); wid = lambda t: w * (1 + belly * math.sin(t * math.pi * .9)) * (1 if t < .8 else (1 - t) / .2 * .9 + .1)
        sp = [c(t) + v(0, -w * .8 * (1 if t < .9 else .4)) for t in T]; ed = [c(t) + v(0, wid(t)) for t in T]; f.put(poly(P_(G, *sp, *ed[::-1])) | np.logical_or.reduce([line(G(*a), G(*b)) for a, b in zip([c(t) for t in T], [c(t) for t in T[1:]])]), 'stl1')
        k = 'stl0' if up_(G) > 0 else 'stl2'
        for a, b in zip(sp, sp[1:]): f.tone(line(G(a[0], a[1] + .4), G(b[0], b[1] + .4)), k)
        for a, b in zip(ed, ed[1:]): f.tone(line(G(a[0], a[1] - .5), G(b[0], b[1] - .5)), 'stl2' if up_(G) > 0 else 'stl0')
        f.put(line(G(-pommel + 1, 0), G(2.4, 0)), 'lth3'); f.put(poly(P_(G, (2, -guard), (3.8, -guard), (3.8, guard), (2, guard))), 'gld1'); f.tone(line(G(3, -guard), G(3, 0)), 'gld0'); f.put(poly(P_(G, (-pommel - 1, -1.1), (-pommel + 1.2, -1.1), (-pommel + 1.2, 1.1), (-pommel - 1, 1.1))), 'gld0')
    return d


def straight(L, w, guard, pommel): return lambda f, G: heroes.blade(f, G.o, G.a, 'w', L, w, guard, pommel)
def axe(L, back_, s):
    def d(f, G):
        f.layer('w'); haft(f, G, -back_, L, 1.1 if s < 1 else 1.2); x = L - 6 * s
        head_(f, G, ((x - 2.6 * s, -2.2 * s), (x + 2.8 * s, -2.2 * s), (x + 2.8 * s, 1), (x - 2.6 * s, 1)), 'stl2')
        head_(f, G, ((x - 2.4 * s, 0), (x + 2.8 * s, 0), (x + 7.4 * s, 7 * s), (x + 5 * s, 9.4 * s), (x, 10 * s), (x - 5 * s, 8 * s)))
        rim(f, G, (x + 7 * s, 7 * s), (x + 5 * s, 9.2 * s), (x, 9.8 * s), (x - 4.8 * s, 8 * s)); shade(f, G, ((x - 2.6 * s, .8), (x - .6 * s, .8), (x - 2.4 * s, 7 * s), (x - 5 * s, 7 * s)))
    return d
def hammer(L, back_, s, w=1.1):
    def d(f, G):
        f.layer('w'); haft(f, G, -back_, L - 1, w); x = L - 3.2 * s
        head_(f, G, ((x - 3 * s, -5.4 * s), (x + 3 * s, -5.4 * s), (x + 3 * s, 6 * s), (x - 3 * s, 6 * s))); rim(f, G, (x + 2.6 * s, -5.2 * s), (x + 2.6 * s, 5.8 * s), c='stl0' if math.sin(math.radians(G.a)) < 0 else 'stl2')
        head_(f, G, ((x - 3.6 * s, 5 * s), (x + 3.6 * s, 5 * s), (x + 3.6 * s, 6.8 * s), (x - 3.6 * s, 6.8 * s)), 'stl2'); rim(f, G, (x - 2.4 * s, -5.2 * s), (x - 2.4 * s, 5.8 * s), c='stl2' if math.sin(math.radians(G.a)) < 0 else 'stl0')
    return d
def pick(L, back_, s):
    def d(f, G):
        f.layer('w'); haft(f, G, -back_, L, 1.1); x = L - 3 * s
        head_(f, G, ((x - 2 * s, -4 * s), (x + 2 * s, -4 * s), (x + 2 * s, 3 * s), (x + .4 * s, 8 * s), (x - 3 * s, 12 * s), (x - 1.6 * s, 7 * s), (x - 2 * s, 3 * s))); rim(f, G, (x + 1.6 * s, -3.6 * s), (x + 1.6 * s, 3 * s), (x, 7.6 * s), (x - 2.6 * s, 11.4 * s)); shade(f, G, ((x - 3 * s, -4 * s), (x - s, -4 * s), (x - s, 6 * s), (x - 3 * s, 6 * s)))
    return d
def club(L, back_, s):
    def d(f, G):
        f.layer('w'); u = up_(G); f.put(poly(P_(G, (-back_, -1.1), (L * .4, -1.5 * s), (L - 3, -3 * s), (L, -1.8 * s), (L, 1.8 * s), (L - 3, 3 * s), (L * .4, 1.5 * s), (-back_, 1.1))), 'lth1')
        f.tone(poly(P_(G, (-back_, .5 * u), (L * .4, .5 * u), (L, 1.2 * u), (L, 6 * u), (-back_, 6 * u))), 'lth2'); f.tone(poly(P_(G, (L * .45, -.6 * u), (L - 1, -1.4 * u), (L - 1, -6 * u), (L * .45, -6 * u))), 'lth0')
        for x in (L * .55, L * .8): f.tone(line(G(x, -4 * s), G(x, 4 * s)), 'stl2')
    return d
def flail(L, back_, s, chain=5):
    def d(f, G):
        f.layer('w'); haft(f, G, -back_, L, 1.1); t = G(L, 0); hang = getattr(G, 'hang', False); k = t + v(1 if math.cos(math.radians(G.a)) > -.2 else -1, chain) if hang else t + rot(v(chain, 0), G.a); f.put(line(t, k), 'stl3'); c = k + (v(0, 3 * s) if hang else rot(v(3 * s, 0), G.a)); R = 3.4 * s
        for q in range(0, 360, 60): f.put(line(c, c + rot(v(R + 1.6, 0), q + 15)), 'stl2')
        m = np.hypot(PX - c[0], PY - c[1]) <= R; f.put(m, 'stl1'); f.tone(np.hypot(PX - c[0] + 1.1, PY - c[1] + 1.3) <= R * .5, 'stl0'); f.tone(m & (np.hypot(PX - c[0] + 1.2, PY - c[1] + 1.4) > R * .98), 'stl2')
    return d
def sickle(f, G):
    f.layer('w'); haft(f, G, -4, 7, 1.1); c = v(13, 2); o = [c + v(7.4 * math.cos(q), 9 * math.sin(q)) for q in np.radians(np.linspace(200, 395, 14))]; i = [c + v(.4 - 0, 1) + v(5.2 * math.cos(q), 6.2 * math.sin(q)) for q in np.radians(np.linspace(200, 395, 14))]
    f.put(poly(P_(G, *o, *i[::-1])), 'stl1')
    for a, b in zip(o, o[1:]): f.tone(line(G(*(a * .94 + c * .06)), G(*(b * .94 + c * .06))), 'stl0')
    f.put(poly(P_(G, (5.6, -1.6), (7.6, -1.6), (7.6, 1.6), (5.6, 1.6))), 'stl2')
def spear(L, back_, prongs=1):
    def d(f, G):
        f.layer('w'); haft(f, G, -back_, L - 8, 1.05); x = L - 9
        if prongs == 1: head_(f, G, ((x, -1.2), (x + 2.6, -2.6), (L, 0), (x + 2.6, 2.6), (x, 1.2)), 'stl0'); shade(f, G, ((x, .3 * up_(G)), (L, .3 * up_(G)), (x + 2.6, 4 * up_(G)), (x, 4 * up_(G))))
        else:
            rim(f, G, (x, -3), (x, 3), c='stl2')
            for y in (-3, 0, 3): rim(f, G, (x, y), (L - (0 if y == 0 else 1.6), y), c='stl0' if y <= 0 else 'stl1')
        f.put(poly(P_(G, (x - 1.6, -1.3), (x, -1.3), (x, 1.3), (x - 1.6, 1.3))), 'gld1')
    return d
def fists(f, G): f.layer('w')
def staff_(L, back_):
    def d(f, G): f.layer('w'); haft(f, G, -back_, L, 1.2); f.put(poly(P_(G, (L - 3, -1.6), (L, -1.6), (L, 1.6), (L - 3, 1.6))) | poly(P_(G, (-back_, -1.6), (-back_ + 3, -1.6), (-back_ + 3, 1.6), (-back_, 1.6))), 'gld1')
    return d


# drawing -> motion, drawer, reach
DRAW = {
 'longsword': ('swing', longsword, 30), 'scimitar': ('swing', curved(29, 1.7, 7, belly=.5), 28), 'axe': ('swing', axe(24, 6, .82), 23), 'mace': ('swing', mace, 27), 'warhammer': ('swing', hammer(25, 6, .8), 24),
 'flail': ('swing', flail(15, 6, 1.), 25), 'pick': ('swing', pick(23, 6, .8), 22), 'club': ('swing', club(26, 5, 1.), 25), 'sickle': ('swing', sickle, 18),
 'dagger': ('thrust', dagger, 16), 'shortsword': ('thrust', straight(22, 1.6, 3, 4), 22), 'rapier': ('thrust', rapier, 36), 'spear': ('thrust', spear(38, 14), 38), 'trident': ('thrust', spear(36, 14, 3), 36), 'fist': ('punch', fists, 0),
 'greatsword': ('heavy', greatsword, 43), 'falchion': ('heavy', curved(40, 2.1, 8, 4.4, 14, .6), 38), 'greataxe': ('heavy', axe(37, 16, 1.12), 36), 'maul': ('heavy', hammer(36, 16, 1.15, 1.2), 35), 'greatpick': ('heavy', pick(36, 16, 1.1), 34),
 'greatclub': ('heavy', club(37, 15, 1.25), 36), 'greatflail': ('heavy', flail(24, 16, 1.3, 6), 36),
 'shortbow': ('shoot', bow(17, 1.5, 4.4), 0), 'longbow': ('shoot', bow(26, 1.6, 6), 0)}
LEVEL = ('spear', 'trident', 'javelin')      # these fly level, the rest turn over
SECOND = {'dagger': dagger, 'shortsword': straight(22, 1.6, 3, 4), 'axe': axe(20, 5, .7), 'sickle': sickle, 'mace': mace, 'longsword': longsword}      # in the far hand
STANCE = dict(punch='guard', aim='aim', snap='one', staff='pole', drive='pole', swing='one', thrust='one', heavy='two', shoot='bow')


def spread(a, about, deg=0, d=(0, 0), squash=1.):
    """Turn, squash and move whole pixels."""
    o = np.zeros_like(a); y, x = np.mgrid[0:H, 0:W]; X, Y = x + .5 - about[0] - d[0], (y + .5 - about[1] - d[1]) / squash; t = math.radians(deg); u = X * math.cos(t) + Y * math.sin(t) + about[0]; w = -X * math.sin(t) + Y * math.cos(t) + about[1]
    i, j = np.floor(u).astype(int), np.floor(w).astype(int); ok = (i >= 0) & (j >= 0) & (i < W) & (j < H); o[ok] = a[j[ok], i[ok]]; return o


def flat(a, c, d, k=.42):
    """Laid down: every row keeps its light pixels, so thin things stay whole."""
    a = np.roll(a[::-1], int(2 * c) - H, 0); o = np.zeros_like(a); rank = np.full(256, 5); rank[[39, 29, 25]] = 9; rank[[40, 30, 26]] = 7; best = np.zeros((H, W), int)
    for y, x in np.argwhere(a > 0):
        X, Y = int(round(x + d[0])), int(math.floor((y + .5 - c) * k + c + d[1]))
        if 0 <= X < W and 0 <= Y < OY and rank[a[y, x]] > best[Y, X]: o[Y, X] = a[y, x]; best[Y, X] = rank[a[y, x]]
    return o


def floor(name, dx=0, m=None):
    """Dropped: it lies by the body, seen almost from the side."""
    f = Frame(); m_, fn, L = DRAW[name]; m = m or m_
    if m in ('aim', 'snap'): fn(f, At(v(4, -20), 0), dict(draw=0, bolt=False)); a = cells(f); c = (OX + 4, OY - 20); d = (2, 17.4)
    elif m == 'shoot': fn(f, At(v(4, -20), -90 if name.endswith('bow') and 'cross' not in name else 0), dict(hn=v(4, -20), hf=v(4, -20), draw=0)); a = cells(f); c = (OX + 4, OY - 20); d = (6, 17.4)
    else: g = v(-4 + dx + (6 if L > 32 else 0), -20); fn(f, At(g, 0)); a = cells(f); c = (g[0] + OX, OY - 20); d = (0, 18 if L < 30 else 17)
    return flat(a, c[1], d)


def main_layer(name, k, r, m=None):
    """The weapon and the trace of its blow."""
    m_, fn, L = DRAW[name]; m = m or m_
    if r.get('floor'): return floor(name, m=m)
    if name == 'fist' : return effect_(name, r)
    if r.get('gone'): return Z      # thrown
    f = Frame(); a = r.get('al', r['a']) if name in LEVEL else r['a']
    if m in ('thrust', 'snap') and not k.startswith(('attack', 'cast', 'throw', 'reload')): a = a + 24 if k != 'down_4' else a
    if m in ('aim', 'snap'):
        r = {**r, 'draw': r.get('draw', 1), 'bolt': r.get('bolt', r.get('draw', 1) == 1 and not k.startswith('reload'))}
        if name.endswith('-empty') and not k.startswith(('attack', 'reload')): r |= dict(draw=0, bolt=False)
        G = At(r['hn' if m == 'snap' else 'hf'], a); fn(f, G, r); w = cells(f); w[OY:] = 0; return w
    if k == 'down_4' and L > 32: a = 9
    if m == 'shoot': fn(f, At(r['hf'], a), r)
    else: G = At(r['hn'], a); G.hang = 'smear' not in r; fn(f, G)
    w = cells(f); w[OY:] = 0; e = effect_(name, r); return np.where(w > 0, w, e)


def effect_(name, r):
    if name == 'fist' and ('foot' in r or 'streak' in r):      # two lines of air behind the fist or the boot
        f = Frame(); f.layer('s'); at, u = (r['foot'] + v(2, 1), rot(v(1, 0), -24)) if 'foot' in r else (r['hn'], v(1, 0)); q = v(-u[1], u[0])
        for s, a, b in ((4, 13, 3), (7, 18, 8)): f.put(line(at - u * a + q * s, at - u * b + q * s), 'fx1')
        f.keep |= f.a > 0; return cells(f)
    f = Frame(); L = DRAW[name][2]
    if 'smear' in r and L: heroes.smear(f, r['hn'] + rot(v(L - 1, 0), r['a']), *r['smear'][:2], min(r['smear'][2], L * .8))
    elif 'streak' in r: return streaks(f, r, max(L, 6)) if L else Z
    else: return Z
    return big(cells(f))


def off_layer(name, k, r):
    if name in (None, ''): return Z
    if name == 'shield':
        if r.get('floor'): return LIE_()[k][0]
        s = shield({**r, 'hf': v(14.5, -29.5)} if k == 'down_4' else r)
        if k == 'down_4': ys, xs = np.nonzero(s); c = (xs.mean() + .5, ys.mean() + .5); s = spread(s, c, 24, (34 - c[0], 71 - c[1]))
        return s
    if r.get('floor'): a = floor_second(name); return a
    f = Frame(); SECOND[name](f, At(r['hf'], r['ao'])); a = cells(f); a[OY:] = 0; return a


def floor_second(name):
    f = Frame(); g = v(24, -20); SECOND[name](f, At(g, 0)); return flat(cells(f), OY - 20, (0, 18))


def LIE_():
    if not LIE: painted(True)
    return LIE
