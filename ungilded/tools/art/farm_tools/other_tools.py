"""Sowing, watering, picking and the scythe."""
import sys; from clips import MORE; import swings; from swings import *; import held as K
LOWER = dict(sow=20, water=20, scythe=10)      # rows more under the feet of the front pictures: the bed lies there
def lower_(f, x0):
    """From the front the game looks down steeper than the figure is drawn: what reaches past x0 lies lower."""
    if f.vw != 'front' or getattr(f, 'low', 0): return
    P = f.P; f.low = 1; f.P = lambda a: P(a) + v(0, .25 * max(0, a[0] - x0))
class Held:
    """One of the older things to hold (tools.py) in the hands of the new body."""
    def __init__(s, k): s.k = k
    def hands(s, q): return dict(r=np.asarray(q['r'], float), l=np.asarray(q['l'], float))
    def frame(s, q): r = np.asarray(q['r'], float); return r, r + v(3, 0, 0), v(1, 0, 0), v(0, 0, -1), v(0, 1, 0)
    def draw(s, f, q):
        f.hand = s.hands(q)
        if isinstance(s.k, Can6): lower_(f, q['r'][0])
        if f.vw == 'back' and s.k.over: s.k.over(f, q)      # it falls on the far side of him
        s.k.draw(f, q)
    def over(s, f, q):
        f.hand = s.hands(q)
        if f.vw != 'back' and s.k.over: s.k.over(f, q)
class Can6(K.Can):
    def hands(s, q): return dict(r=q['r'], l=q['l'])
    def over(s, f, q):
        if f.vw != 'front' or not q.get('pour'): return K.Can.over(s, f, q)
        c, d, u = s.frame(q); e = f.P(c + d * 15.4 + u * 1) + v(0, 3); g = 14. + f.dy + 2; o = []      # down onto the near half of the bed
        for i in range(17):
            t = (i / 17 + .055 * q['pour']) % 1; x = (i * 7 % 11 - 5) * (.25 + t * .85); p = np.floor(e + v(x - 1.5 * t, (g + (i * 5 % 7) - e[1]) * t ** 1.25))
            o += [(p, 'pal0'), (p + v(0, 1), 'pal1')] if t < .93 else [(p + v(-1, 0), 'pal1'), (p + v(1, 0), 'pal0')]
        dots(f, 'fx/water', o)
class Bag6(K.Bag):
    def over(s, f, q):
        """Seeds in an arc from the open hand to the ground."""
        j = q.get('seed', 0)
        if not j: return
        a = np.asarray(q['r'], float); o = []
        R_ = np.random.default_rng(7 + j)
        if f.vw == 'front':      # over the near half of the bed
            h0 = f.P(a)
            for i in range(15):
                t = R_.uniform(.08, .4) if j == 1 else (R_.uniform(.45, .95) if i < 9 else 1.); x = np.floor(h0 + (v(R_.uniform(-9, 11), 11 + f.dy + R_.uniform(0, 9)) - h0) * v(t, t ** 1.7)); o += [(x, 'gld0')] + ([(x + v(1, 0), 'gld1')] if i % 3 == 0 else []) + ([(x + v(0, 1), 'brn0')] if i % 4 == 1 else [])
        else:
            for i in range(13):
                to = v(R_.uniform(17, 28) if f.vw == 'front' else a[0] + R_.uniform(8, 20), R_.uniform(-7, 7) + dict(back=a[1] + 3, front=2, side=1)[f.vw], 0); t = R_.uniform(.12, .45) if j == 1 else R_.uniform(.5, 1.)
                p = lerp(a, to, t); p[2] = max(a[2] * (1 - t * t) + 14 * t * (1 - t), 0); x = np.floor(f.P(p)); o += [(x, 'gld0')] + ([(x + v(1, 0), 'gld1')] if i % 3 == 0 else []) + ([(x + v(0, 1), 'brn0')] if i % 4 == 1 else [])
        dots(f, 'fx/seed', o)
class Crop6(K.Crop):
    def draw(s, f, q): K.Crop.draw(s, f, dict(q, l=q['r']) if q.get('one') else q)      # held up in the right hand alone
class Scythe6(Hoe3):
    """A long bent-in blade that lies flat just over the ground. d comes from the turn: g['hoe'] is how far the shaft points to his right."""
    length = 37.
    def hands(s, q): r = np.asarray(q['r'], float); return dict(l=r, r=r + unit(np.asarray(q['d'], float)) * q['gap'])
    def blade(s, q):
        b, e, d, _, _ = s.frame(q); F = unit(v(d[0], d[1], 0)); L = v(F[1], -F[0], 0); return [e + L * 24 * t - F * 8 * t * t for t in np.linspace(0, 1, 13)], F
    def tip(s, q): return s.frame(q)[1]
    def draw(s, f, q):
        lower_(f, 13); b, e, d, _, _ = s.frame(q); pole(f, b, e, ('lth1', 'lth0')); B, F = s.blade(q); f.layer('tool/head'); low = [f.P(p) for p in B]; T = np.linspace(0, 1, 13); top = [f.P(p + F * 3.2 * (1 - t ** 3) + v(0, 0, (5 if f.vw == 'front' else 3) * (1 - t ** 3))) for p, t in zip(B, T)]
        f.put(poly(low + top[::-1]) | pline(low), 'stl1'); f.tone(pline(top[:-1]), 'stl2'); f.tone(pline(low), 'stl0'); f.keep |= f.a > 0
def turned(q, a, out, deep=0):
    """The shaft from the hands down to the ground, a degrees to his right."""
    r = np.asarray(q['r'], float); s_ = -min(.95, (r[2] - 1.2) / (37. - 2.7)); c = math.sqrt(1 - s_ * s_); t = math.radians(a); return v(math.cos(t) * c, math.sin(t) * c, s_)
def sweep(f, a, b, tool):
    if hasattr(tool, 'arc'): return tool.arc(f, a, b)
    if not isinstance(tool, Scythe6): return hoe.smear5(f, a, b, tool)
    lower_(f, 13); f.layer('fx/smear'); n = 16; P0 = []; A, C = a['turn'], b['turn']
    for i in range(n + 1):
        t = i / n; q = dict(b, r=lerp(a['r'], b['r'], t)); q['d'] = turned(q, A + (C - A) * t, 0); B, F = tool.blade(q); P0.append((f.P(B[1] + F * 2), f.P(B[1] - F * 5), t))
    for (o0, i0, t0), (o1, i1, t1) in zip(P0, P0[1:]):
        if t0 > .15: w = t0; f.put(poly([o0, o1, lerp(o1, i1, w), lerp(o0, i0, w)]) | line(o0, o1), 'fx0' if t0 > .55 else 'fx1')
def grass(f, q, c):
    t = (sum(c['ms'][:q['at']]) + c['ms'][q['at']] / 2 - 80 - 60) / 1000
    if not 0 < t < .24: return
    o = []; m = -1 if f.vw == 'front' else 1
    for i in range(9):
        a = math.radians(40 - i * 13); g = v(30 * math.cos(a), 30 * math.sin(a), 2); p = f.P(g) + v((i % 3 - 1) * 60 * t, -(90 + i * 31 % 60) * t + 330 * t * t); p[1] = min(p[1], f.P(v(g[0], g[1], 0))[1]); o += [(p, 'grn1'), (p + v(1, -1), 'grn1'), (p + v(1, 0) if i % 2 else p + v(2, -1), 'grn2')]
    dots(f, 'fx/grass', o)
def crop6(k): c = Crop6(); c.kind = k; return c
ALL = dict(hx=0, hz=23, hy=0, lean=6, bend=4, twist=0, nod=10)
def shots7(name, vw):
    c = CL[name]; T = c['tool']; hoe.use(); h.MS, h.HOE, h.KEYI = c['ms'], T, c['key']; Q = []
    for i in range(len(c['ms'])):
        g = {**ALL, **c['q'][i], **c.get(vw, {}).get(i, {})}
        q = dict(at=i, vw=vw, name=name, hip=(g['hx'], g['hz']), dip=g['twist'] * -.25, fl=(7, 0, 0), fr=(-9, 0, 0), wide=.4 if vw == 'side' else 4.2, tool=T, stuck=False, smear=i in c.get('smear', ()), back=7 if vw == 'front' else 0, foot_r=(-9, 0), tuft=0, hem=0, hemy=0, spot=v(26, 0, 0), gap=9, **{k: g[k] for k in ('hy', 'lean', 'bend', 'twist', 'nod')}, **{k: x for k, x in g.items() if k not in ALL and k != 'turn'})
        for k in 'rl':
            if k in q: q[k] = np.asarray(q[k], float)
        if 'turn' in g:
            q['turn'] = g['turn']; old = h.aim; h.aim = turned
            try: settle(q, vw, dict(hoe=g['turn'], out=0), None)
            finally: h.aim = old
        else:
            b = Body(q)
            for k in 'rl':      # a hand that cannot reach comes nearer to the shoulder
                S = b.sh[k] if vw != 'side' else lerp(b.top - b.cu * 2, b.sh[k], .4); D = q[k] - S; L = np.linalg.norm(D); far = UA + FA + 1.1
                if L > far: print(f'  {name} {vw} {i}: hand {k} was {L - far:.1f} px too far'); q[k] = S + D * far / L
        Q.append(q)
    return Q
n7 = dict(shots=shots7, C={}, V={}, pin=None)
CL.update(
    sow=dict(n7, ms=MORE['sow'][1], key=2, tool=Held(Bag6()), over=1, q=[
        dict(hx=-1, hz=23, lean=6, twist=-14, nod=20, r=(9, 1, 27), l=(10, -5, 30)),
        dict(hx=-3, hz=22.6, lean=-2, twist=26, nod=6, r=(-6, 12, 32), l=(10, -5, 30)),
        dict(hx=1.5, hz=22.2, lean=12, twist=-18, nod=14, r=(19, 5, 37), l=(9, -5, 30), seed=1),
        dict(hx=2, hz=21.8, lean=15, twist=-26, nod=18, r=(20, -2, 32), l=(9, -5, 30), seed=2)],
        front={0: dict(r=(9, 0, 26)), 1: dict(r=(-2, 19, 33)), 2: dict(r=(17, 9, 33)), 3: dict(r=(18, 3, 28))}, back={0: dict(r=(9, 2, 26)), 1: dict(r=(-2, 19, 33)), 2: dict(r=(13, 17, 35)), 3: dict(r=(15, 15, 31))}),
    water=dict(n7, ms=MORE['water'][1], key=2, tool=Held(Can6()), over=1, q=[
        dict(hx=-1.5, hz=23, lean=0, twist=6, nod=8, r=(12, 5, 32), l=(10, -3, 26), tip=-8),
        dict(hx=0, hz=22.2, lean=10, nod=14, r=(17, 5, 32), l=(9, -4, 27), tip=20),
        *[dict(hx=1, hz=21.6, lean=17, twist=-6, nod=20, r=(19, 5, 30.5), l=(9, -4, 25), tip=42, pour=p) for p in (1, 2, 3)]],
front={0: dict(r=(11, 7, 32), l=(5, -9, 25), w=-50), 1: dict(r=(14, 4, 32), l=(8, -7, 28), w=-30, tip=8), **{i: dict(r=(16, 3, 33), l=(10, -6, 29), w=-20, tip=30) for i in (2, 3, 4)}},
        back={0: dict(r=(8, 8, 33), l=(3, -9.5, 24), w=-60), 1: dict(r=(9, 13, 33), l=(3, -9.5, 24), w=-58), **{i: dict(r=(9, 15, 33), l=(3, -9.5, 24), w=-55, tip=34) for i in (2, 3, 4)}}),
    **{f'pick_{k}': dict(n7, ms=MORE['pick_turnip'][1], key=1, tool=Held(crop6(k)), over=1, q=[
        dict(hx=-6, hz=17, lean=46, bend=16, nod=36, r=(16, 3, 10), l=(17, -1, 11), out=None),
        dict(hx=-7, hz=18, lean=36, bend=10, nod=28, r=(15, 3, 15.5), l=(16, -1, 16.5), out=1),
        dict(hx=-4, hz=21.4, lean=6, bend=0, nod=10, r=(14, 3, 28), l=(15, -1, 29), out=9),
        dict(hx=-2, hz=23, lean=-4, bend=-4, nod=-2, r=(12, 4, 45), l=(8, -6, 25), one=1, out=9)],
        front={0: dict(r=(12, 2.4, 14), l=(12, -2.4, 14)), 1: dict(r=(12, 2.4, 17), l=(12, -2.4, 17)), 2: dict(r=(12, 2.4, 28), l=(12, -2.4, 28)), 3: dict(r=(6, 19, 46), l=(6, -9, 25))},
        back={0: dict(r=(14, 11, 14), l=(14, 6, 14)), 1: dict(r=(14, 12, 18), l=(14, 7, 18)), 2: dict(r=(12, 13, 30), l=(12, 8, 30)), 3: dict(r=(6, 19, 47), l=(6, -9, 25))}) for k in ('turnip', 'carrot', 'potato')},
    scythe=dict(n7, ms=MORE['scythe'][1], key=2, smear=(1, 2, 3), tool=Scythe6(), cut=1, q=[
        dict(hx=-3, hy=2, hz=21.6, lean=12, twist=34, nod=16, r=(7, 2, 27), turn=74),
        dict(hx=-2, hy=1, hz=21, lean=15, twist=16, nod=18, r=(9, 0, 26), turn=38),
        dict(hx=-1, hy=0, hz=20.6, lean=17, twist=-4, nod=20, r=(9, -2, 25.5), turn=4),
        dict(hx=-1, hy=-2, hz=20, lean=18, twist=-28, nod=20, r=(8, -4, 25), turn=-44),
        dict(hx=-2, hy=-1, hz=21.6, lean=12, twist=-14, nod=16, r=(8, -3, 26.5), turn=-30)],
        front={i: dict(r=(x, y, 29), **({'turn': 86} if i == 0 else {})) for i, (x, y) in enumerate(((0, 2), (2, 0), (2, -2), (2, -4), (2, -3)))}))
_pics = swings.pictures6
def pictures7(a):
    name, vw = a; c = CL[name]
    if c.get('shots') is not shots7: return _pics(a)
    h.smear = sweep; h.SHIPPED.extend(x for x in ('F7F3DF', '9FB4BE') if x not in h.SHIPPED); h.soil = (lambda f, q: q['tool'].over(f, q)) if c.get('over') else (lambda f, q: grass(f, q, c)); prev, o = None, []
    up = LOWER.get(name, 0) if vw == 'front' else 0; h.LIFT[vw] -= up
    for q in shots7(name, vw): o.append(checked(pic(draw(vw, q, prev)), f"{name} {vw} {q['at']}")); prev = q
    h.LIFT[vw] += up
    if up:
        big = [Image.new('RGBA', (p.width, H + up)) for p in o]; [b.paste(p, (0, up)) for b, p in zip(big, o)]; o = big
    return o
