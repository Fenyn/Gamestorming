"""Hoe, pickaxe and both axe swings."""
import sys; import hoe; from hoe import *
hoe.use(); _soil = h.soil; _aim = h.aim; VWS = ('side', 'front', 'back')

class Pick5(Hoe3):
    """Two points on a curved head, square to the handle."""
    length = 30.
    def tip(s, q): _, e, d, n, _ = s.frame(q); return e - d * 3.4 + n * 9.6
    def draw(s, f, q):
        b, e, d, n, k = s.frame(q); pole(f, b, e); f.layer('tool/head'); T = np.linspace(-1, 1, 9)
        P = [(e - d * (.4 + t * t * 3.4) + n * 9.6 * t, 1.7 * (1 - abs(t)) + .5) for t in T]
        for (a, u), (c, w) in zip(P, P[1:]): f.put(hull([f.P(p + d * i * r + k * j * r) for p, r in ((a, u), (c, w)) for i in (-1, 1) for j in (-1, 1)]), 'stl1')
        for (a, u), (c, w) in zip(P, P[1:]): f.tone(line(f.P(a + d * u), f.P(c + d * w)), 'stl0')
        f.tone(line(f.P(P[3][0] - d * 1.6), f.P(P[5][0] - d * 1.6)), 'stl2'); f.keep |= f.a > 0
class Axe5(Hoe3):
    length = 28.
    def tip(s, q): _, e, d, n, _ = s.frame(q); return e - d * 1.6 + n * 8
    def draw(s, f, q):
        b, e, d, n, k = s.frame(q); pole(f, b, e); f.layer('tool/head'); A = lambda i, j, w: f.P(e + d * i + n * j + k * w)
        f.put(hull([A(i, j, w * g) for i, j, g in ((-3.2, -2.6, 1.5), (.8, -2.6, 1.5), (.8, 1.6, 1.5), (-3.2, 1.6, 1.5)) for w in (-1, 1)]), 'stl2')
        f.put(hull([A(i, j, w * g) for i, j, g in ((-2.8, 0, 1.4), (.6, 0, 1.4), (3, 7.4, .5), (-6, 7.4, .5), (-1.6, 8.6, .4)) for w in (-1, 1)]), 'stl1')
        f.tone(line(A(3, 7.4, 0), A(-1.6, 8.6, 0)) | line(A(-1.6, 8.6, 0), A(-6, 7.4, 0)), 'stl0'); f.keep |= f.a > 0
def pole(f, b, e, c=('lth1', 'lth0')):
    f.layer('tool/pole'); p0, p1 = f.P(b), f.P(e); u = (p1 - p0) / max(np.hypot(*(p1 - p0)), .1); m = v(-u[1], u[0]); m = m if m[1] < 0 or (m[1] == 0 and m[0] < 0) else -m
    f.put(poly([p0 - m * 1.1, p1 - m * 1.1, p1 + m * 1.1, p0 + m * 1.1]) | line(p0, p1), c[0]); f.tone(line(p0 + m * .6, p1 + m * .6), c[1]); f.keep |= f.a > 0

CHIPS = [(-50, -90), (-20, -130), (15, -115), (40, -85), (-75, -60), (60, -55)]
def chips(f, q, c):
    """Splinters fly back from the struck face, each on its own path."""
    k, S = c['chips'], c['hit']; t = (sum(c['ms'][:q['at']]) + c['ms'][q['at']] / 2 - sum(c['ms'][:S])) / 1000
    if not 0 < t < .24: return
    s = -1 if f.vw == 'back' else 1; g = f.P(q['tipat']); o = []; low = f.P(v(q['tipat'][0], q['tipat'][1], 0))[1]
    for i, (vx, vy) in enumerate(CHIPS):
        p = g + v(vx * t * s, vy * t + 420 * t * t); p[1] = min(p[1], low); o += [(p + v(*z), n) for *z, n in ((0, 0, k[0]), (1, 0, k[0]), (0, 1, k[1]), (1, 1, k[2]))[:4 if i % 2 else 2]]
    if q['at'] == S and c.get('spark'): o += [(g + v(x, y), 'fx0') for x, y in ((0, 0), (1, 0), (0, 1), (1, 1), (-2, 0), (-3, 0), (-4, 0), (3, 0), (4, 0), (5, 0), (0, -2), (0, -3), (1, 3), (1, 4), (-2, -2), (-3, -3), (3, -2), (4, -3), (-2, 3), (3, 3))]
    dots(f, 'fx/chips', o)

n6 = dict(ms=MS5, key=3, hit=3, pin=(3, 4), smear=(2, 3))
CL = dict(hoe=dict(n6, tool=HOE, C=C5, V=VIEW5, soil=1),
    pickaxe=dict(n6, tool=Pick5(), chips=('stl0', 'stl1', 'stl2'), spark=1, C={**C5, 'hoe': [130, 82, 34, -12, -12, -20], 'rx': [4, 12, 15, 10, 9.5, 4], 'rz': [41, 42, 33, 20, 19, 23]},
        V=dict(side={}, front={**VIEW5['front'], 'hoe': [130, 62, 24, -12, -12, -20], 'out': [.7, .7, .8, 1.6, 1.6, 1.5]}, back={**VIEW5['back'], 'hoe': [130, 82, 34, -12, -12, -20]})),
    axe=dict(n6, tool=Axe5(), chips=('gld0', 'lth0', 'lth1'), C={**C5, 'hoe': [138, 84, 34, -2, -2, 6], 'rx': [3, 11, 14, 11, 10.5, 7], 'rz': [39, 40, 34, 25, 24, 26], 'lean': [-6, 0, 10, 18, 20, 12], 'hz': [22.4, 22.6, 21.8, 20.4, 19.4, 21], 'nod': [4, 6, 8, 12, 14, 10], 'hx': [-2.6, -2.6, -3, -4, -4.2, -3.8]},
        V=dict(side={}, front={**VIEW5['front'], 'hoe': [138, 66, 28, -2, -2, 6], 'rz': [40, 36, 32, 25, 24, 26], 'out': [.7, .7, .8, 1.5, 1.5, 1.4]}, back={**VIEW5['back']})),
    axe_low=dict(n6, tool=Axe5(), chips=('gld0', 'lth0', 'lth1'), C={**C5, 'hoe': [132, 82, 30, -28, -28, -32], 'rx': [4, 12, 15, 9, 8.5, 4], 'rz': [41, 42, 33, 21, 20, 22]},
        V=dict(side={}, front={**VIEW5['front'], 'hoe': [132, 62, 22, -28, -28, -32], 'out': [.7, .7, .8, 1.4, 1.4, 1.3]}, back=VIEW5['back'])))

def put(q, vw, r, a, out, gap=None):
    """The tool at a given place. Where an arm is too short the tool comes straight to it, as it is held."""
    t = math.radians(a); q['r'] = np.asarray(r, float); q['d'] = unit(v(math.cos(t), out, math.sin(t))); q['moved'] = 0; q['gap'] = gap or q['gap']; b = Body(q)
    for _ in range(300):
        o = over_reach(q, vw); sd = max(o, key=o.get)
        if o[sd] <= .02: break
        q['r'] = q['r'] + unit(b.sh[sd] - HOE.hands(q)[sd]) * max(o[sd] * .3, .02)
def shots6(name, vw):
    """The pictures of a clip as joints."""
    c = CL[name]; T = c['tool']; hoe.use(); h.MS, h.HOE, h.KEYI = c['ms'], T, c['key']; n = len(c['ms']); g_ = {**C5, **c['C'], **c['V'].get(vw, {})}; Q = []; pin = None; hit, sett = c['pin'] or (None, None)
    for i in range(n):
        g = {k: a[i] for k, a in g_.items()}
        q = dict(at=i, vw=vw, name=name, hip=(g['hx'], g['hz']), hy=g['hy'], lean=g['lean'], bend=g['bend'], twist=g['twist'], nod=g['nod'], dip=g['twist'] * -.25, r=(g['rx'], g['ry'], g['rz']), gap=g['gap'], fl=(7, 0, 0), fr=(-9, 0, 0),
                 wide=.4 if vw == 'side' else 4.2, tool=T, stuck=bool(c.get('soil')) and i in (3, 4), smear=i in c['smear'], back=7 if vw == 'front' else 0, foot_r=(-9, 0), tuft=0, hem=0, hemy=0)
        if i == sett: g['hoe'] = math.degrees(math.atan2(Q[hit]['d'][2], Q[hit]['d'][0]))
        m = c.get('mid', {}).get(vw, {}).get(i)
        if m is None: settle(q, vw, g, pin if i == sett else None)
        elif i == sett: q['r'], q['d'], q['moved'], q['gap'] = Q[hit]['r'].copy(), Q[hit]['d'], 0, Q[hit]['gap']
        else: put(q, vw, *m)
        if i == hit: pin = T.frame(q)[1]
        Q.append(q)
    for q in Q:
        q['spot'] = pin + T.frame(Q[hit])[3] * 3;
        if c.get('mid'):
            q['r0'] = Q[hit]['r'][0]; g = pin[2] * (-1 if vw == 'front' else 1)
            if c.get('soil'): q['spot'] = v(pin[0] + (g + (2.2 if vw == 'front' else -4)) / (.57 if vw == 'front' else .36), pin[1], 0)      # the ground line runs across the blade
        q['tipat'] = T.tip(Q[hit]) if hasattr(T, 'tip') else pin
    for q, t, m in zip(Q, (0, -1, -2, 1, 0, 0), (0, 0, -1, 1, 0, 0)): q['tuft'] = t if vw == 'side' else 0; q['hem'] = m
    return Q
def pictures6(a):
    name, vw = a; c = CL[name]; h.SHIPPED.extend(x for x in ('F7F3DF', '9FB4BE') if x not in h.SHIPPED); h.soil = _soil if c.get('soil') else (lambda f, q: chips(f, q, c)); prev, o = None, []
    if c.get('mid'): fn = h.soil; h.soil = lambda f, q: c['after'](f, q, c, fn)
    for q in c.get('shots', shots6)(name, vw): o.append(checked(pic(draw(vw, q, prev)), f"{name} {vw} {q['at']}")); prev = q
    return o
