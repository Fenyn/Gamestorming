"""Aldric's fishing clips, with the rod tip and the hand of each picture."""
import sys, json, other_tools; from other_tools import *
REACH = 49.
class Rod9:
    length, butt = REACH, 9.
    def hands(s, q): return dict(r=np.asarray(q['r'], float), l=np.asarray(q['l'], float))
    def curve(s, q):
        r = np.asarray(q['r' if not q.get('left') else 'l'], float); d = unit(np.asarray(q['d'], float)); B = np.asarray(q.get('curve', (0, 0, 0)), float); L = q.get('len', REACH)
        P = [r + d * L * t + B * t ** 2.4 for t in np.linspace(0, 1, 15)]; return r - d * s.butt, P, d
    def frame(s, q): b, P, d = s.curve(q); return b, P[-1], d, v(0, 0, 1), v(0, 1, 0)
    def draw(s, f, q):
        b, P, d = s.curve(q); f.layer('tool/rod'); X = [f.P(p) for p in P]
        f.put(pline(X), 'lth1'); f.tone(pline(X[9:]), 'lth0'); a, c = f.P(b), f.P(P[1]); m = v(0, 1) if abs((c - a)[0]) > abs((c - a)[1]) else v(1, 0)
        f.put(line(a, c) | line(a + m, c + m), 'brn2'); f.tone(line(a, c), 'brn1'); g = f.P(P[0] + d * 5) + v(0, 2)      # grip and reel
        if not q.get('left'): f.put(blob([g + v(*p) for p in ((-2, -1), (0, -2), (2, -1), (2, 1), (0, 2), (-2, 1))]), 'stl1'); f.tone(line(g + v(-1, -1), g + v(0, -1)), 'stl0')
        f.keep |= f.a > 0; t = np.floor(X[-1]); q['tippx'] = [int(t[0]) + OX, int(t[1]) + OY]; g = np.floor(f.P(np.asarray(q['r'], float))); q['handpx'] = [int(g[0]) + OX, int(g[1]) + OY + 2]
        if q.get('fish'): s.fish(f, q)
    def fish(s, f, q):
        """A silver fish hung from his right hand by the mouth."""
        c = np.floor(f.P(np.asarray(q['r'], float))) + v(.5, 2.5); f.layer('crop'); B = [(-1, 0), (1, 0), (2.6, 3), (3.4, 7), (2.6, 11), (.8, 15), (-.8, 15), (-2.6, 11), (-3.4, 7), (-2.6, 3)]
        body = blob([c + v(*p) for p in B]); f.put(body, 'stl1'); f.put(poly([c + v(*p) for p in ((0, 14), (3.6, 19), (0, 17.6), (-3.6, 19))]), 'stl2'); f.put(poly([c + v(*p) for p in ((3, 6), (5, 8), (2.8, 10))]), 'stl2')
        f.tone(body & (PX < c[0] - .6), 'pal0'); f.tone(body & (PX > c[0] + 1.8), 'stl2'); f.tone(line(c + v(-1, 2), c + v(-1, 2)), 'ink0' if 'ink0' in IDX else 'brn3'); f.keep |= f.a > 0
    def arc(s, f, a, b):
        """The way of the tip since the last picture."""
        f.layer('fx/smear'); n = 14; T = []
        for i in range(n + 1): t = i / n; q = dict(b, r=lerp(np.asarray(a['r'], float), np.asarray(b['r'], float), t), d=unit(lerp(unit(v(*a['d'])), unit(v(*b['d'])), t))); T.append(f.P(s.curve(q)[1][-1]))
        for i in range(5, n): f.put(line(T[i], T[i + 1]) | (line(T[i] + v(0, 1), T[i + 1] + v(0, 1)) if i > 9 else line(T[i], T[i + 1])), 'fx0' if i > 8 else 'fx1')
def way(a, side=0): t = math.radians(a); return (math.cos(t), side, math.sin(t))
A9 = dict(side=dict(ready=way(132), cast=[way(142), way(88), way(48), way(16), way(24)], wait=36, reel=62),
    front=dict(ready=(-.45, .34, .82), cast=[(-.6, .3, .74), (.02, .3, .95), (.5, .42, .75), (.85, .5, .32), (.75, .55, .42)], wait=(.5, .62, .52), reel=(.3, .5, .8)))
A9['back'] = A9['front']
def poses(part, w):
    A = A9[w]; W = w != 'side'; near = dict(lean=2, twist=4, nod=8)
    def low(r, d, k=7, drop=0): r, d = v(*r), unit(v(*d)); return tuple(r - d * k + v(0, -3 if W else 0, -drop))      # the left hand on the end of the grip
    def reel(r, d, i, R): r, d = v(*r), unit(v(*d)); t = i * math.tau / 4; return tuple(r + d * 5 + v(0, -3, -2.5) + v(math.cos(t) * R, 0, -math.sin(t) * R))
    if part == 'ready': r = (0, 9, 42) if not W else (3, 13, 41); return [dict(hx=-3, hz=22.4, lean=-7, twist=26, nod=4, r=r, l=low(r, A['ready']), d=A['ready'])]
    if part == 'cast':
        R = [(-2, 9, 43), (8, 5, 47), (15, 3, 41), (14, 2, 33), (15, 2, 32)] if not W else [(0, 13, 42), (7, 9, 42), (13, 7, 35), (15, 8, 32), (14, 8, 31)]
        B = [dict(hx=-3.6, hz=22.4, lean=-9, twist=30, nod=2), dict(hx=-1.5, hz=22.8, lean=2, twist=8, nod=6), dict(hx=1, hz=22, lean=13, twist=-10, nod=8), dict(hx=1.8, hz=21.4, lean=18, twist=-18, nod=12), dict(hx=1.2, hz=21.8, lean=14, twist=-14, nod=10)]
        return [dict(b, r=r, d=d, l=low(r, d), curve=c) for b, r, d, c in zip(B, R, A['cast'], ((0, 0, -3), (-9, 0, -2), (-3, 0, 3), (3, 0, -5), (1, 0, -3)))]
    if part == 'wait':
        o = []
        for i, up in enumerate((0, 1.5, 3, 1.5)):
            d = way(A['wait'] + up) if not W else (A['wait'][0], A['wait'][1], A['wait'][2] + up * .06); sink = (0, .6, 1.1, .6)[i] if W else 0; r = (12, 3, 29 - sink)
            o.append(dict(near, hx=-1, hz=23 - sink, lean=2 + sink * 2, twist=4 - sink * 2, r=r, d=d, l=reel(r, d, i, 1.8), curve=(2, 0, -4 - up * .5)))
        return o
    if part == 'reel':
        o = []
        for i, up in enumerate((0, 2.5, 5, 2.5)):
            d = way(A['reel'] + up) if not W else (A['reel'][0], A['reel'][1], A['reel'][2] + up * .012); r = (11, 3, 32) if not W else (12, 3, 31); o.append(dict(hx=-4.4, hz=21.4, lean=-9, twist=6, nod=6, r=r, d=d, l=reel(r, d, i, 2.8), curve=(13, 2, -17 - up) if not W else (12, 6, -17 - up)))
        return o
    n = part == 'show'; up = dict(left=1, d=(.05, -.22, .97), len=44)
    return [dict(hx=-3, hz=20, lean=24, nod=22, twist=-8, r=(15, 5, 20), l=(7, -12, 24), **up), dict(hx=-2, hz=22, lean=8, nod=8, twist=4, r=(14, 9, 36 if n else 33), l=(6, -12, 26), fish=not n, **up), dict(hx=-1.5, hz=23, lean=-5, nod=-2, twist=8, r=(6, 19, 45), l=(5, -12, 27), fish=not n, **up)]
T9 = dict(show=[90, 90, 1020], ready=[400], cast=[100, 40, 40, 80, 200], wait=[260] * 4, reel=[90] * 4, catch=[90, 90, 1020])
ROD = Rod9()
for k, T in T9.items(): CL['fish_' + k] = dict(ms=T, key=2, tool=ROD, over=1, smear=(1, 2, 3) if k == 'cast' else (), shots=shots7, C={}, V={}, pin=None, q=[])
Rod9.over = lambda s, f, q: None
def job9(a):
    n, w = a; src = 'front' if n in ('fish_catch', 'fish_show') else w; CL[n].update(q=poses(n[5:], src)); tips = []; keep = other_tools.shots7
    def cap(name, vw): Q = keep(name, vw); tips.extend(Q); return Q
    other_tools.shots7 = cap; CL[n]['shots'] = cap; P = pictures7((n, src)); other_tools.shots7 = keep; return P, [q['tippx'] for q in tips], [q['handpx'] for q in tips]
