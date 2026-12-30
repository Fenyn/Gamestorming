"""Hooks and helpers for armor on the fight pictures, and the leather look. The poses of arms5.py stay as they are: use(SET), then draw(kind, pose, off).
Soft parts keep the outline of the outfit. A shoulder cap is one rigid piece that stays on its joint and gets smaller as the arm goes up."""
from shafts5 import *
import arms5 as A5, fight5 as F5, motions5
MAIN, SECOND, LEATHER = (13, 14, 15, 16), (17, 18, 19, 20), (25, 26, 27, 28)
NOW, POSE = {}, {}


# ---- where the bones are
_arm, _leg = heroes.arm, heroes.leg
def arm(f, sh, h, far, *a, **k):
    r = _arm(f, sh, h, far, *a, **k); J = f.__dict__.setdefault('J', {}); J['arm_far' if far else 'arm_near'] = [np.asarray(q, float) for q in (sh, r[0], r[1])]; return r
def leg(f, hip, ank, ang, far, side=-1, lens=(heroes.THIGH, heroes.SHIN)):
    _leg(f, hip, ank, ang, far, side, lens); k = max(1, np.hypot(*(ank - hip)) / (sum(lens) - .05)); kn, an = ik(hip, ank, *(q * k for q in lens), side)
    f.__dict__.setdefault('J', {})['leg_far' if far else 'leg_near'] = [np.asarray(q, float) for q in (hip, kn, an)]
heroes.arm, heroes.leg = arm, leg
STANDING = {'leg_near': [v(-3.5, -22), v(-7.6, -13), v(-11.6, -5)], 'leg_far': [v(6, -22), v(9.6, -13), v(9.6, -5)]}      # the shipped standing legs are pictures


class Bone:
    """A place t along the bone from a, s across it. +s is the side that looks up or forward."""
    def __init__(s, a, b, flip=False):
        s.a = np.asarray(a, float); d = np.asarray(b, float) - s.a; s.n = np.hypot(*d); s.u = d / max(s.n, 1e-6); s.w = v(-s.u[1], s.u[0]); s.w = -s.w if flip else s.w
    def __call__(s, t, x): return s.a + s.u * t + s.w * x
    def to(s, t): return s.a + s.u * t


def turned(a, b, share):
    """A bone from a that follows the turn of a-b away from straight down only in part, as a shoulder piece does."""
    d = np.asarray(b, float) - a; g = math.degrees(math.atan2(d[1], d[0])) - 90; g = (g + 180) % 360 - 180; r = math.radians(90 + g * share); return a, np.asarray(a, float) + 10 * v(math.cos(r), math.sin(r))


LIGHT = v(-.25, -.97)
def recolor(f, test, to):
    for i, (n, a) in enumerate(f.layers):
        if not test(n): continue
        o = a.copy()
        for x, y in to.items():
            if x in IDX: o[a == IDX[x]] = IDX[y]
        f.layers[i] = (n, o)


def insert(f, after, name, paint, before=False):
    """Paint a new layer right over (or under) the last layer whose name starts with after."""
    at = [i for i, (n, _) in enumerate(f.layers) if n.startswith(after)]
    if not at: return
    k = min(at) if before else max(at) + 1; g = Frame(); g.layer(name); paint(g); f.keep &= ~np.logical_or.reduce([a > 0 for _, a in g.layers]); f.keep |= g.keep; m = np.logical_or.reduce([a > 0 for _, a in g.layers]); e = shift(m, 0, 1) & ~m; under(f, f.layers[:k], e)
    f.layers[k:k] = [(name, a) for _, a in g.layers]


def under(f, layers, e, deep=False):
    """The hard parts below a piece get darker along its lower edge."""
    for _, a in layers:
        for r in ('stl', 'lth'):
            for j in (2, 1, 0): a[e & (a == IDX[f'{r}{j}'])] = IDX[f'{r}{3 if deep else j + 1}']


def limbs(f): return [(n, n.endswith('far')) for n in ('arm_far', 'arm_near') if n in f.J]
def legs_(f):
    J = {**STANDING, **{k: x for k, x in f.J.items() if k.startswith('leg')}}
    return [(n, 'kick_near' if n == 'leg_near' and any(m.startswith('kick_near') for m, _ in f.layers) else n, n.endswith('far'), J[n]) for n in ('leg_far', 'leg_near')]


_drape, _draw = A5.drape, A5.draw


def use(name):
    s = SETS_[name]; NOW.clear(); NOW.update(s); g = dict(CHEST=s['chest'], SL=s['SL'], BR=s['BR'])
    for m in (F5, A5, motions5):
        for k, x in g.items(): setattr(m, k, x)


def drape(f):
    _drape(f)
    f.__dict__.setdefault('J', {}); NOW['paint'](f)
A5.drape = drape


def draw(kind, p, off='shield', post=None):
    POSE.clear(); POSE.update({**A5.B, **p}); return _draw(kind, p, off, post)


# ---- materials. Slots 64 and up are armor
RAMPS = dict(scl='EBCB8A B98F4C 6E4C2A 412E22', sci='D3CEBF 98928A 5B5653 353130', met='CAD4C7 A5AB9D 757D77 525654 363737', und='363737 26282A', hid='A8705A 7E4B3E 5C352F 38211F', trm='E5C47C CFA65C 967749', plt='D6DADC 9BA1AA 6C727E 494D59 2F313A')      # scl, sci and plt keep the slot numbers of the game's files
SLOT6, HEX6 = {}, {}
for r_, s_ in RAMPS.items():
    for k_, c_ in enumerate(s_.split()):
        n_ = f'{r_}{k_}'; SLOT6[n_] = 64 + len(SLOT6); HEX6[SLOT6[n_]] = c_
        if n_ not in raster.NAMES: raster.NAMES.append(n_); raster.IDX[n_] = len(raster.NAMES) - 1
raster.DOWNIDX = np.concatenate([raster.DOWNIDX, np.arange(len(raster.DOWNIDX), len(raster.NAMES), dtype=raster.DOWNIDX.dtype)])
heroes.DOWNIDX = raster.DOWNIDX; F5.FAM.update(SLOT6)
C_ALL = {'1': 'met0', '2': 'met1', '3': 'met2', '4': 'met3', '5': 'met4', 'U': 'und0', 'V': 'und1', 'h': 'hid0', 'i': 'hid1', 'j': 'hid2', 'k': 'hid3', 'g': 'trm0', 'G': 'trm2'}
OLD = dict(a=13, b=14, c=15, C=16, n=17, N=18, m=19, K=20, d=25, e=26, f=27, F=28)
CH = {}      # rows 22 to 38, columns 26 to 39 of the body
CH['leather2'] = '''
...nNnnnN.....
..iiNnnnNj....
.iiiiNnNijjj..
iiiiiiNijjjj..
ihhiiiiijjjj..
ihiiiiikjjjj..
ii1iii1kj1jj..
iiiiiiikjjjj..
iiiiiiikjjjj..
.i1iii1kj1jj..
.iiiiiikjjjj..
.iiiiiikjjj...
.j1iii1kj1j...
.jiiiiikjjj...
.eeeeeeegef...
.FFFFFFFGFF...
.jiiijiikjj...
'''
def chest(name):
    o = np.zeros((72, 64), np.uint8); C = C_ALL
    for y, r in enumerate(CH[name].strip('\n').split('\n'), 22):
        for x, k in enumerate(r, 26):
            if k != '.': o[y, x] = IDX[C[k]] if k in C else Q[OLD[k]]
    return o


def solid(g, m, r, k=1, lit=True, wide=2, last=3):
    """Three flat tones: the base, a shade on the lower right, one short light on the upper left."""
    if not m.any(): return m
    n = lambda j: f'{r}{min(max(j, 0), last)}'
    g.put(m, n(k)); g.tone(m & ~shift(m, -wide, -1), n(k + 1))
    if lit:
        e = m & ~shift(m, 1, 1) & shift(m, -1, 0); d = -PX * .5 - PY; v_ = d[m]; g.tone(e & (d > np.percentile(v_, 62)), n(k - 1))
    g.keep |= m; return m


def at(f, name): return next((i for i, (n, _) in enumerate(f.layers) if n == name), None)
def put_in(f, name, paint, clear=()):
    """Paint a layer again in its own place."""
    i = at(f, name)
    if i is None: return
    g = Frame(); g.layer(name); paint(g); o = np.zeros((H, W), np.uint8)
    for _, a in g.layers: o = np.where(a > 0, a, o)
    f.keep = f.keep & ~(o > 0) | g.keep; f.layers[i] = (name, o)
    for n in clear:
        j = at(f, n)
        if j is not None: f.layers[j] = (n, np.zeros((H, W), np.uint8))


def cap(s, e, far=False):
    """The bone of a shoulder cap: it stays on top of the joint, follows the arm in part and gets smaller as the arm goes up."""
    d = np.asarray(e, float) - s; g = abs((math.degrees(math.atan2(d[1], d[0])) - 90 + 180) % 360 - 180); B = Bone(*turned(s, e, float(np.interp(g, (0, 90, 170), (.6, .55, .4)))), flip=True)
    z = float(np.interp(g, (40, 95, 140), (1, .86, .72))) * (.88 if far else 1.); o = float(np.interp(g, (60, 140), (0, -.8))); return lambda t, x: B(t * z + o, x * z)


def gap(f):
    """The dark gap between the near arm and the body behind it."""
    m = np.logical_or.reduce([a > 0 for n, a in f.layers if n.startswith('arm_near')]); e = (shift(m, 1, 0) | shift(m, 0, 1)) & ~m
    for n, a in f.layers:
        if n.startswith(('torso', 'leg_', 'kick')) or n.startswith('arm_far') and not n.endswith('fist'):
            for r, to in (('met', 'met4'), ('hid', 'hid3'), ('plt', 'und1'), ('scl', 'scl3'), ('trs', 'trs2')):
                for j in range(4 if r != 'trs' else 2): a[e & (a == IDX[f'{r}{j}'])] = IDX[to]
            for k in range(13, 16): a[e & (a == Q[k])] = Q[16]


def panels(f, long, w, shade, trim=None, back='met4', follow=.85):
    """The skirt in two halves. Each hangs from the belt and turns with its own thigh; the lining shows between them."""
    b = POSE['body']; L = {n: (pre, J) for n, pre, far, J in legs_(f)}; low = {}
    kick = at(f, 'torso_hips/kick_skirt') is not None; walk = POSE.get('walk')
    for n, x0, x1, k in (('leg_far', 0, 5.4, 1), ('leg_near', -7.2, 1.2, 0)):
        hip, kn, an = L[n][1]; hip = np.asarray(hip, float); dy = b[1] if not walk else 0
        d = np.asarray(kn, float) - hip; g = math.degrees(math.atan2(d[1], d[0])) - 90; g = (g + 180) % 360 - 180; r = math.radians(90 + max(min(g, 78 if g < 0 else 62), -96) * (0 if walk else follow(g) if callable(follow) else follow)); u = v(math.cos(r), math.sin(r))
        a0, a1 = v(x0 + b[0], -28.4 + dy), v(x1 + b[0], -28.4 + dy); raised = g < -45
        if raised: c = hip + v(-1, -.6); p = v(-u[1], u[0]); p = p if p[1] > 0 else -p; q = [a0, a1, c - p * 5.6 + u * 2.5, c - p * 5.4 + u * long, c + p * 5.2 + u * (long - .6), c + p * 6 + u * long * .25, a0 + v(0, long * .55)]
        else: q = [a0, a1, a1 + u * long + v(w * .35 if n == 'leg_far' else .4, 0), a0 + u * (long - .6) + v(-w * .55 if n == 'leg_near' else 0, 0)]
        low[n] = (poly(q), u, k, q[-1], q[-2], [])
    for i, (n, a) in enumerate(f.layers):
        if n.endswith('trousers_seat'): a = a.copy(); a[PX < b[0] - 6.5] = 0; f.layers[i] = (n, a)
    name = 'torso_hips/tunic_skirt'
    def lining(g):
        u0, u1 = low['leg_near'][3], low['leg_far'][4]; m = poly([v(-6 + b[0], -28 + b[1]), v(5 + b[0], -28 + b[1]), u1 + v(-2, -2.5), low['leg_near'][4] + v(0, -3.), u0 + v(2, -3)]) if not kick else poly([v(-6 + b[0], -28 + b[1]), v(5 + b[0], -28 + b[1]), v(4 + b[0], -28 + b[1] + long * .75), v(-5 + b[0], -28 + b[1] + long * .9)])
        g.put(m, back)
    def one(g, n):
        m, u, k, l, r, folds = low[n]; shade(g, m, u, k)
        s = PX * u[0] + PY * u[1]; edge = m & ~shift(m, -int(round(u[0] * 1.4)), -int(round(u[1] * 1.4)))
        if trim: g.tone(edge, trim[k])
        for q in folds:
            for r_ in ('hid',): g.tone(q & (np.isin(g.a, [IDX[f'{r_}{j}'] for j in range(3)])), f'{r_}3')
    def both(g): lining(g); one(g, 'leg_far'); None if kick else one(g, 'leg_near')
    put_in(f, name, both)
    if kick: put_in(f, 'torso_hips/kick_skirt', lambda g: one(g, 'leg_near'))


# ---- the sets
def leather(f):
    for n, far in limbs(f):
        s, e, h = f.J[n]; k = 2 if far else 1; K = cap(s, e, far)
        def spaulder(g):
            solid(g, poly([K(.4, -4.8), K(.4, 4.8), K(4.6, 6), K(5, 0), K(4.6, -6)]), 'hid', k + 1, lit=False)
            m = poly([K(-3.8, -3), K(-4.4, .5), K(-3.6, 3.4), K(1.4, 5.8), K(1.9, 0), K(1.4, -5.8)]); g.put(m, f'hid{k}'); g.keep |= m
            g.tone(m & ~shift(m, 0, 1), f'hid{k - 1}'); g.tone(line(K(1.5, -5.6), K(2, 0)) | line(K(2, 0), K(1.5, 5.6)), 'hid3')
            if not far:
                for x in (-3.4, 0, 3.4): g.tone(at_px(K(3.7, x)), 'met0')
        insert(f, n + '/sleeve', n + '/cap', spaulder)
    def shade(g, m, u, k):
        solid(g, m, 'hid', 1 + k, lit=False); x = PX * -u[1] + PY * u[0]; c = x[m].mean(); g.tone(m & (np.abs(x - c) < .5), 'hid3')
    panels(f, 7.5, 2, shade, None, back='hid3'); gap(f)
def at_px(p): return (np.abs(PX - round(p[0])) < .5) & (np.abs(PY - round(p[1])) < .5)


HID = [SLOT6[f'hid{j}'] for j in range(4)]
SETS_ = {'leather2': dict(paint=leather, chest=chest('leather2'), SL=MAIN, BR=HID)}
