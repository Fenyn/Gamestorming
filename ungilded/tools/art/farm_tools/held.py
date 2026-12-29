"""What he holds. Each kind gives the places of both hands and draws itself at them, at one size in every picture."""
from body import *
import raster
# the colours of the roots in the field (tools/art/outer/build_crops.gd), beside Aldric's own list
CROPS = dict(pur0='AA649C', pur1='924C88', org0='E6802C', org1='D06820', org2='B4521A')
for _n, _h in CROPS.items(): PAL[_n] = tuple(int(_h[j:j + 2], 16) for j in (0, 2, 4)); NAMES.append(_n); IDX[_n] = len(NAMES) - 1; raster.LUT[IDX[_n]] = (*PAL[_n], 255); raster.DOWNIDX = np.append(raster.DOWNIDX, IDX[_n]).astype(np.uint8)


class Kind:
    over = None
    def __init__(s, **k): s.__dict__.update(k)


class Can(Kind):
    """The can hangs from his right hand. q: r (right hand), tip (degrees the spout goes down), pour 0 to 2."""
    def frame(s, q):
        t, w = math.radians(q['tip']), math.radians(q.get('w', 0)); d = v(math.cos(t) * math.cos(w), -math.cos(t) * math.sin(w), -math.sin(t)); u = v(math.sin(t) * math.cos(w), -math.sin(t) * math.sin(w), math.cos(t)); c = np.asarray(q['r'], float) - u * 9.6 + d * 1; return c, d, u
    def hands(s, q): c, d, u = s.frame(q); return dict(r=np.asarray(q['r'], float), l=np.asarray(q['l'], float) if 'l' in q else c - d * 7.5 - u * .5 + v(0, -3, 0))
    def draw(s, f, q):
        c, d, u = s.frame(q); k = np.cross(d, u); P = f.P; ring = lambda h, r=5.: [c + u * h + (d * math.cos(t) + k * math.sin(t)) * r for t in np.linspace(0, math.tau, 16, endpoint=False)]
        f.layer('tool/can'); spout = [P(c + d * 4.5 - u * 3), P(c + d * 13 + u * 1.6)]; back = f.vw == 'back'
        def nose():
            f.put(poly([spout[0] + v(-1.4, -1), spout[0] + v(1.2, 1.4), spout[1] + v(1, 1), spout[1] + v(-1, -.6)]) | line(*spout), 'stl2'); f.tone(line(spout[0] + v(0, -1), spout[1] + v(0, -1)), 'stl1')
            r = [P(c + d * (13.4 + b) + u * (1.8 + b * .2) + (u * math.cos(t) * .9 - d * math.cos(t) * .5 + k * math.sin(t)) * 2.6) for b in (0, 1.5) for t in np.linspace(0, math.tau, 10, endpoint=False)]; f.put(hull(r), 'stl0')
        if back: nose()
        for a in (1, -1): f.put(pline([P(c + u * 5 + d * -5), P(c + u * 9 + d * -3), P(c + u * 10 + d * 1), P(c + u * 8.6 + d * 4.6), P(c + u * 5 + d * 5)]), 'stl2')
        f.put(pline([P(c - d * 5 + u * 3), P(c - d * 8.6 + u * 2), P(c - d * 8.4 - u * 3), P(c - d * 5 - u * 4)]), 'stl2')
        m = hull([P(p) for h in (-5.4, 5.4) for p in ring(h)]); f.put(m, 'stl1'); cc = P(c); ax = P(c + u) - cc; ax = ax / max(np.hypot(*ax), .1); q1 = (PX - cc[0]) * -ax[1] + (PY - cc[1]) * ax[0]; f.tone(m & (q1 < -2.8), 'stl0'); f.tone(m & (q1 > 2.8), 'stl2')
        near = lambda h: [p for p in ring(h) if (p - c) @ v(0, 1, 0) * (1 if f.vw == 'side' else 0) + (p - c) @ v(1, 0, 0) * dict(side=0, front=1, back=-1)[f.vw] > -.5]
        for h in (-3.4, 3.2):
            r = sorted((P(p) for p in near(h)), key=lambda p: p @ v(-ax[1], ax[0])); f.tone(pline(r) & m, 'stl2')
        if not back: nose()
        f.keep |= f.a > 0
    def over(s, f, q):
        j = q.get('pour', 0)
        if not j: return
        c, d, u = s.frame(q); e = f.P(c + d * 15.4 + u * 1) + v(0, 3.4); g = f.P(v((c + d * 15)[0] + 3, (c + d * 15)[1], 0))[1]; g = min(g, 4 + f.dy); out = []
        for i, (x, t) in enumerate(((0, .10), (2, .2), (-1, .34), (3, .42), (1, .55), (4, .66), (-1, .72), (2, .85), (5, .93), (0, 1.), (4, 1.))):
            t = (t + .13 * (j - 1)) % 1.02 if j > 1 else t; x = x * (1 if f.vw == 'side' else .9) - (0 if f.vw == 'side' else 1.5); p = e + v(x * (.4 + t * .8), (g - e[1]) * t)
            out += [(p, 'pal0'), (p + v(0, 1), 'pal1')] if t < .95 else [(p, 'pal1')]
        dots(f, 'fx/water', out)


class Bag(Kind):
    """The seed bag at his left hip on the strap he wears. q: r (throwing hand), seed 0 to 2."""
    lip = v(12, -2, 30.5)
    def at(s, f): return v(8.5, 0, 27) if f.vw == 'side' else v(7, -4.5, 24.5)
    def hands(s, q): return dict(r=np.asarray(q['r'], float), l=s.lip + v(0, 0 if q['vw'] == 'side' else -4, 0 if q['vw'] == 'side' else -2))
    def draw(s, f, q):
        c = f.P(s.at(f)) + v(q['hip'][0], STANDHZ - 3 - q['hip'][1]) * .5; f.layer('tool/bag'); f.put(blob([c + v(*p) for p in ((-4, -4.4), (0, -3.6), (4, -5), (5, -1), (6, 4), (3, 7.4), (-2, 7.6), (-5.4, 5), (-5.4, 0))]), 'brn1')
        m = f.a > 0; f.tone(m & (PX > c[0] + 2.4), 'brn2'); f.tone(m & (PY > c[1] + 4), 'brn2'); f.tone(line(c + v(-4, -3.6), c + v(4, -4)), 'brn0'); f.tone(line(c + v(-4, -1.6), c + v(4.6, -2)), 'brn3'); f.tone(line(c + v(1, 0), c + v(2, 4)), 'brn2')
        if f.vw == 'side': f.put(line(f.P(v(6, 1, 32)), f.P(v(1.5, 1, 39))), 'lth2')
        f.keep |= f.a > 0
    def over(s, f, q):
        j = q.get('seed', 0)
        if not j: return
        h = f.P(f.hand['r']); a = ((4, 1), (6, 3), (5, 6), (8, 5), (9, 9), (7, 11), (11, 8), (12, 13), (9, 16), (13, 18), (10, 21), (14, 23)); g = f.P(v(24, 0, 0))[1]
        if f.vw != 'side': sg = -1 if f.vw == 'front' else 1; a = [(sg * x * .8, y) for x, y in a]
        dots(f, 'fx/seed', [(v(h[0] + x + 2 * (j - 1) * (-1 if f.vw == 'front' else 1), min(h[1] + y + 11 * (j - 1), min(g, 4 + f.dy))), 'gld0' if i % 3 else 'brn0') for i, (x, y) in enumerate(a) if j == 1 or i > 1])


class Crop(Kind):
    """A root pulled by its leaves. q: r and l (hands), out (px the root is out of the soil, or None before it shows)."""
    kind = 'turnip'
    LEAF = dict(turnip=(((-1, -7), (-7, -12), 'grn2'), ((1, -7), (10, -10), 'grn2'), ((0, -7), (3, -15), 'grn2'), ((1, -7), (8, -15), 'grn1')),
                carrot=(((0, -7), (-5, -14), 'grn2'), ((0, -7), (7, -13), 'grn2'), ((0, -7), (1, -17), 'grn1'), ((0, -7), (5, -16), 'grn1')),
                potato=(((0, -5), (-6, -11), 'grn3'), ((0, -5), (7, -10), 'grn3'), ((0, -5), (2, -13), 'grn2'), ((0, -5), (6, -14), 'grn2')))
    def hands(s, q): return dict(r=np.asarray(q['r'], float), l=np.asarray(q['l'], float))
    def draw(s, f, q):
        if q.get('out') is None: return
        h = (np.asarray(q['r'], float) + np.asarray(q['l'], float)) / 2; c = np.floor(f.P(h) + v(1.6 if f.vw == 'side' else 0, 10.)) + .5; air = q['out'] > 4; f.layer('crop'); floor = f.P(v(h[0], 0, 0))[1]
        for a, b, k in s.LEAF[s.kind]:
            p, e = c + v(*a), c + v(*b); f.put(line(p, e), k); e = lerp(p, e, .92); f.put(blob([e + v(-2, 2), e + v(-1.6, -2.4), e + v(1, -3), e + v(2.2, 0), e + v(1, 2.6)]), k); f.tone(line(e + v(-1, -2), e + v(0, 1)), {'grn1': 'grn0', 'grn2': 'grn1', 'grn3': 'grn2'}[k])
        s.root(f, c, None if air else floor)
        if not air: f.put(blob([v(c[0] + x, floor + y) for x, y in ((-8, 2.4), (-5, .4), (0, 1.2), (5, .2), (8.6, 2.4), (0, 3.6))]), 'lth2'); f.tone(line(v(c[0] - 5, floor + 1), v(c[0] - 2, floor + 1.4)), 'lth1')
        f.keep |= f.a > 0
    def root(s, f, c, cut):
        cut = PY < (99 if cut is None else cut + 2)
        if s.kind == 'turnip':
            m = blob([c + v(*p) for p in ((-5, -3), (-3.6, -6.4), (0, -7.4), (3.6, -6.4), (5, -3), (5, -.6), (3.4, 1.4), (1, 2.4), (-1, 2.4), (-3.4, 1.4), (-5, -.6))]) & cut; m = m | (line(c + v(0, 2), c + v(0, 4)) & cut); f.put(m, 'pal0'); f.tone(m & (PX - c[0] > 2.4 - (PY - c[1] + 3) * .5), 'pal2'); f.tone(m & (PY < c[1] - 3.4 - ((PX - c[0]) / 3) ** 2 * .7), 'pur1'); f.tone(m & (PY < c[1] - 5) & (PX > c[0] + 1), 'pur0')
        elif s.kind == 'carrot':
            m = blob([c + v(*p) for p in ((-2.8, -6), (0, -7.4), (2.8, -6), (2, -1), (.6, 4), (-.6, 4), (-2, -1))]) & cut; f.put(m, 'org0'); f.tone(m & (PX > c[0] + .8), 'org1'); f.tone((line(c + v(-2, -3), c + v(0, -3)) | line(c + v(-1, 0), c + v(.5, 0))) & m, 'org2')
        else:
            for x, y in ((-4, -3), (3.4, -3.4), (0, 0)):
                m = blob([c + v(x + a, y + b) for a, b in ((-3, 0), (-1.6, -2.4), (1.6, -2.2), (3, .2), (1.4, 2.2), (-1.8, 2.2))]) & cut; f.put(m, 'lth0'); f.tone(m & ((PX - c[0] - x) + (PY - c[1] - y) > 1.6), 'lth1'); f.tone(line(c + v(x - 1, y - 1), c + v(x, y - 1)), 'skn2')
