"""The body, the arms, the smear and the soil of a tool swing."""
import os, sys
sys.dont_write_bytecode = True
from check_picture import *
PH, PT = math.cos(math.atan(SE)), math.sin(math.atan(SE))
FB, BB = PL.parts('front')[1], None
HEADS = {}


def rx(axis, a, p):
    c, s = math.cos(a), math.sin(a); return p * c + np.cross(axis, p) * s + axis * (axis @ p) * (1 - c)


class Body:
    """Joints in px. lean: hips to breast. bend: more lean of the breast. twist: left shoulder back. dip: right shoulder down."""
    def __init__(s, q):
        r = math.radians; F, R, U = v(1, 0, 0), v(0, 1, 0), v(0, 0, 1); lo, hi = r(q['lean']), r(q['lean'] + q.get('bend', 8)); s.hip = v(q['hip'][0], q.get('hy', 0), q['hip'][1])
        tilt = lambda a, p: rx(R, a, p); s.pf = tilt(lo * .55, F); s.pu = tilt(lo * .55, U); s.pr = R
        s.u1 = tilt(lo, U); s.mid = s.hip + s.u1 * 7; s.cu = tilt(hi, U); t = r(q.get('twist', 0)); cf, cr = tilt(hi, F), R
        s.cf, s.cr = rx(s.cu, -t * -1 if False else t, cf), rx(s.cu, t, cr); d = r(q.get('dip', 0)); s.cr = rx(s.cf, d, s.cr); s.top = s.mid + s.cu * 8.4
        s.sh = dict(r=s.top - s.cu * 2 + s.cr * 7, l=s.top - s.cu * 2 - s.cr * 7); s.neck = s.top + s.cu * 1.2


def L_(N): return N[1] < .5


def neat(f):
    """No spurs one pixel wide on the cloth."""
    for _ in range(3): z = f.a > 0; f.a[z & (sum(shift(z, *q).astype(int) for q in ((1, 0), (-1, 0), (0, 1), (0, -1))) <= 1)] = 0


def trunk(f, b, q, P, vw):
    """The painted coat laid round the body: front rows on the front half, back rows on the back half."""
    tex_f, tex_b = FB, coat('back'); near = {}; lag = v(q.get('hem', 0), q.get('hemy', 0), 0)
    for t in np.linspace(0, 1, 110):
        row = 38 - t * 19; k = 1 - t
        if row > 31: a = (row - 31) / 7; c = lerp(b.hip + b.u1 * 2, b.hip - b.pu * 5 + lag, a); F, R = b.pf, b.pr; w, d = 6.3 + 1.7 * a, 4.2 + 1.2 * a; U = b.pu
        else:
            a = (31 - row) / 12; c = lerp(b.hip + b.u1 * 2, b.mid, a / .42) if a < .42 else lerp(b.mid, b.top, (a - .42) / .58); m = min(a / .6, 1); F, R = unit(lerp(b.pf, b.cf, m)), unit(lerp(b.pr, b.cr, m)); w, d = 6.2 + (1. * a if a < .8 else .8 - (a - .8) * 9), 4.2 + .6 * math.sin(math.pi * a) - max(0, a - .8) * 8; U = lerp(b.u1, b.cu, m)
        for h in np.linspace(0, math.tau, 120, endpoint=False):
            sn, cs = math.sin(h), math.cos(h)
            if vw == 'back' and row > 33 and cs > -.1: continue      # the far half of the hem stays hidden
            p = c + R * w * sn + F * d * cs; N = unit(R * sn / w + F * cs / d); y = int(round(row))
            art, x = (tex_f, 10 - sn * 7) if cs >= 0 else (tex_b, 11 + sn * 7.4); i = art[y, int(np.clip(round(x), 0, art.shape[1] - 1))]
            if y >= 37: i = IDX['gld0' if L_(N) else 'gld1']
            if not i:
                if y >= 37 or y < 21: continue
                i = IDX['blu1']
            s = P(p); X, Y = int(math.floor(s[0])), int(math.floor(s[1])); z = f.D(p) * PH + p[2] * PT; L = N[2]; near.setdefault((X, Y), []).append((z, i, L))
    f.layer('torso/body')
    for (X, Y), S in near.items():
        top = max(z for z, _, _ in S); S = [(int(i), L) for z, i, L in S if z > top - 1.6]; C = [i for i, _ in S]; g = [c for c in C if NAMES[c][:3] == 'gld']; C = g if vw == 'back' and len(g) * 4 > len(C) else C; i = max(set(C), key=lambda c: (C.count(c), -c)); L = sum(l for _, l in S) / len(S); n = NAMES[i]
        if n in ('ink0', 'trs2'): n = 'blu2'
        if n == 'blu1' and L > .72 and X < 3: n = 'blu0'
        if n in ('blu0', 'blu1') and L < -.35: n = 'blu2'
        if 0 <= X + OX < W and 0 <= Y + OY < H: f.a[Y + OY, X + OX] = IDX[n]
    neat(f)
    for _ in range(2):
        z = f.a; nb = [shift(z > 0, *o) for o in ((1, 0), (-1, 0), (0, 1), (0, -1))]
        for y, x in np.argwhere((z == 0) & (sum(m.astype(int) for m in nb) >= 3)): z[y, x] = z[y - 1, x] or z[y + 1, x]


def head_art(vw, k):
    """The painted head k rows nodded: towards us the crown comes down over the face, away from us the crown sinks behind and the nape shows."""
    if (vw, k) in HEADS: return HEADS[vw, k]
    hd = PL.parts(vw)[0]; a = hd.copy()
    if vw == 'front' and k > 0:
        a[:] = 0; crown = [7, 7, 6, 7, 6, 7, 8, 7]
        rows = [4, 5, 6] + [crown[i] for i in range(k)] + list(range(7, 19)); rows = rows[:15 + max(0, k - 5)]
        for i, r in enumerate(rows): a[4 + i] = hd[r]
        last = 4 + len(rows) - 1; a[last] = np.where(np.arange(22) < 6, 0, np.where(np.arange(22) > 14, 0, a[last]))
        if k >= 5:      # only the crown shows: what is left of the brow lies in the fringe's shade
            for y, x in np.argwhere(a > 0):
                if NAMES[a[y, x]][:3] in ('skn', 'eyg', 'ink'): a[y, x] = IDX['lth2']
        dy = max(0, k - 1)      # the tuft grows from the top of the crown, which now faces us
        for y in range(4):
            for x in range(22):
                if hd[y, x]: a[min(y + dy, 60), x] = hd[y, x]
        if dy:
            for x in range(9, 15):
                y = 4 + dy
                if a[y, x] == IDX['brn1']: a[y, x] = IDX['brn2']
    elif vw == 'front' and k < 0: a[7:19] = 0; a[7:17] = hd[9:19]; a = np.vstack([np.zeros((2, 22), np.uint8), a[:-2]])
    elif vw == 'back' and k > 0:
        cut = min(k, 5); keep = list(range(5, 19)); [keep.pop(3) for _ in range(cut)]; a[:] = 0; off = 19 - len(keep)
        for i, r in enumerate(keep): a[off + i] = hd[r]
        a[off - 1] = hd[4]
        for y in range(4): a[off - 5 + y] = np.where(a[off - 5 + y] > 0, a[off - 5 + y], hd[y])
    HEADS[vw, k] = a; return a


class Hoe2:
    length, butt = 33.6, 2.7
    def hands(s, q): r = np.asarray(q['r'], float); return dict(r=r, l=r + unit(np.asarray(q['d'], float)) * q['gap'])
    def frame(s, q): d = unit(np.asarray(q['d'], float)); n = unit(np.cross(v(0, 1, 0), d)); b = np.asarray(q['r'], float) - d * s.butt; return b, b + d * s.length, d, n, np.cross(d, n)
    def draw(s, f, q):
        b, e, d, n, k = s.frame(q); f.layer('tool/pole'); p0, p1 = f.P(b), f.P(e); u = (p1 - p0) / max(np.hypot(*(p1 - p0)), .1); m = v(-u[1], u[0]); m = m if m[1] < 0 or (m[1] == 0 and m[0] < 0) else -m
        f.put(poly([p0 - m * 1.1, p1 - m * 1.1, p1 + m * 1.1, p0 + m * 1.1]) | line(p0, p1), 'lth1'); f.tone(line(p0 + m * .6, p1 + m * .6), 'lth0'); f.keep |= f.a > 0
        f.layer('tool/head'); c = [e + d * i + n * j + k * w for i in (-1, 1) for j, w in ((-1.6, 1.8), (6.4, 3.4)) for w in (-w, w)]; f.put(hull([f.P(p) for p in c]), 'stl1')
        f.tone(line(f.P(e + n * 6 - k * 3.2), f.P(e + n * 6 + k * 3.2)), 'stl0'); f.tone(line(f.P(e - n * 1.4 - k * 1.6), f.P(e - n * 1.4 + k * 1.6)), 'stl2')
        if q['stuck']: f.a[max(0, int(math.floor(f.P(v(q['spot'][0], q['spot'][1], 0))[1])) + OY + 1):] = 0       # what is in the soil is not seen
        f.keep |= f.a > 0


def smear(f, a, b, tool):
    """The path of the blade from the last picture to this one: a thin band that fades out at its tail."""
    f.layer('fx/smear'); n = 14; P0 = []
    for i in range(n + 1):
        t = i / n; q = dict(r=lerp(a['r'], b['r'], t), d=unit(lerp(unit(v(*a['d'])), unit(v(*b['d'])), t)), gap=b['gap']); _, e, d, m, _ = tool.frame(q); P0.append((f.P(e + m * 5 + d * 1.4), f.P(e + m * 5 - d * 6), t))
    for (o0, i0, t0), (o1, i1, t1) in zip(P0, P0[1:]):
        if t0 < .3: continue
        w = (t0 - .3) / .7; f.put(poly([o0, o1, lerp(o1, i1, w), lerp(o0, i0, w)]) | line(o0, o1), 'fx0' if t0 > .6 else 'fx1')


def soil(f, q):
    """Crumbs thrown by the hit and by the pull, each on its own path, and the heap round a buried blade."""
    t0 = sum(MS[:q['at']]) + MS[q['at']] / 2; s = 1 if f.vw == 'side' else (-1 if f.vw == 'back' else 1); o = []
    for at, start, set_ in ((q['spot'], T_HIT, SPRAY), (q['spot'], T_FREE, CLODS)):
        t = (t0 - start) / 1000
        if not 0 < t < .2: continue
        g = f.P(v(at[0], at[1], 0))
        for vx, vy, big, c in set_:
            p = v(vx * t * s, vy * t + 340 * t * t)
            if p[1] > 2: continue
            o += [(g + p + v(*q_), k_) for *q_, k_ in (((0, 0, 'lth0'), (1, 0, 'lth0'), (2, 1, 'lth1'), (0, 1, 'lth1'), (1, 1, 'lth1'), (1, 2, 'lth2'), (0, 2, 'lth2')) if big else ((0, 0, 'lth0'), (1, 0, 'lth1'), (0, 1, 'lth1')))]
    if q['stuck']:
        g = f.P(v(q['spot'][0], q['spot'][1], 0)); o += [(g + v(x, y), c) for x, y, c in ((-6, 1, 'lth2'), (-5, 0, 'lth1'), (-4, 0, 'lth1'), (-4, -1, 'lth0'), (-3, 0, 'lth1'), (-2, 1, 'lth2'), (-1, 1, 'lth1'), (0, 1, 'lth2'), (1, 1, 'lth1'), (2, 1, 'lth2'), (3, 0, 'lth1'), (4, 0, 'lth1'), (4, -1, 'lth0'), (5, 0, 'lth1'), (6, 1, 'lth2'))]
    elif T_FREE <= t0 and q['at'] <= FREE + 1:       # earth that still clings to the blade
        _, e, d, n, k = q['tool'].frame(q); g = f.P(e + n * 5); o += [(g + v(x, y), c) for x, y, c in ((-1, 0, 'lth1'), (0, 0, 'lth1'), (1, 0, 'lth2'), (0, 1, 'lth2'), (-1, 1, 'lth2'))[:5 if q['at'] == FREE else 3]]
    dots(f, 'fx/soil', o)


def draw(vw, q, prev=None):
    P0, D0 = proj(YAW[vw]); go = v(step(vw, q) - q['back'], 0, 0); f = Frame(); f.dy = LIFT[vw]; f.P = P = lambda a: P0(np.asarray(a, float) + go) + v(0, f.dy); f.D = lambda a: D0(np.asarray(a, float)); D = lambda a: D0(a); f.vw = vw
    b = Body(q); L = legs(q); hz = q['hip'][1]; hd = q['tool'].hands(q); items = []; H_ = {}; side = vw == 'side'
    for sd, sg in (('l', -1), ('r', 1)):
        S = b.sh[sd] if not side else lerp(b.top - b.cu * 2, b.sh[sd], .4); T = np.asarray(hd[sd], float); gap = np.linalg.norm(T - S) - UA - FA - 1.3
        if gap > .4: print(f"  {vw} {q['at']}: hand {sd} {gap:.1f} px out of reach")
        e = np.asarray(q.get('elbow_' + sd, (-.4, sg * .7, -.8)), float); u, w = reach(S, T, e); E_ = S + u * UA; H_[sd] = T
        a = (arm if side else slim)(f, 'arm_' + sd, S, u, w, P, D, int(side and sg < 0)); items += [(-36 if vw == 'back' and E_[0] > b.top[0] - 2 and q['at'] not in RAISE else f.D(S * .4 + E_ * .6) + (1 if sg > 0 and side else 0), lambda x=a[1][1]: add(f, x)), (-38 if vw == 'back' else f.D(E_ * .4 + T * .6) + 1.5, lambda x=a[0][1]: add(f, x))]
    for sd in 'lr': items.append((-30 + f.D(L[sd][1]) * .1 if not side else (-20 if sd == 'l' else -10), lambda sd=sd: leg(f, 'leg_' + sd, L[sd], hz, P, D, int(side and sd == 'l'))))
    ctr = (b.hip + b.top) / 2
    if side: items.append((f.D(ctr), lambda: side_trunk(f, b, q, P)))
    else: items.append((f.D(ctr) - 1, lambda: (f.layer('head/neck'), f.limb([P(b.top - b.cu), P(lerp(b.neck, hc, .3))], [2.4, 2.4], 'skn' if vw == 'front' else 'lth', 2, mid=-1), trunk(f, b, q, P, vw))))
    nk = P(b.neck); nod = q['nod']; hc = b.neck + rx(v(0, 1, 0), math.radians(nod), v(0, 0, 9)); items.append((max(f.D(hc) + 1, f.D(ctr) - .5 if vw == 'front' else -99), lambda: head(f, vw, nk, q, hc, P, b)))
    bt, e, d, n, _ = q['tool'].frame(q); td = f.D(bt * .35 + e * .65) if not side else (12 if e[1] > -6 else -12); back = vw == 'back'; td = (-40 if e[0] > bt[0] else f.D(hc) - .5) if back else max(td, f.D(hc) + 2) if vw == 'front' and e[0] > bt[0] + 6 else td; td = f.D(hc) if vw == 'front' and nod > 30 else td; items.append((td, lambda: (smear(f, prev, q, q['tool']) if q.get('smear') and prev else None, q['tool'].draw(f, q))))
    for sd in 'lr': items.append(((td + .5 if td > -40 and sd == 'l' else -39) if back else max(td, f.D(H_[sd]) if nod <= 30 or vw != 'front' else td) + .5 if td > -12 else td + .5, lambda sd=sd: fist(f, H_[sd], int(side and sd == 'l'))))
    for _, fn in sorted(items, key=lambda t: t[0]): fn()
    soil(f, q); return f


def side_trunk(f, b, q, P):
    bd = PL.parts('side')[1]; f.layer('hips/seat'); f.limb([P(b.hip + b.pf * .6 - b.pu), P(b.hip + b.u1 * 4)], [5.2, 4.6], 'trs', 1, mid=.1); skirt, chest = bd.copy(), bd.copy(); skirt[:WAIST] = 0; chest[WAIST + 1:] = 0
    la, hi = q['lean'], q['lean'] + q.get('bend', 8); base = P(b.hip + b.u1)
    lay(f, 'torso/skirt', shear(skirt, la * .55 - q.get('hem', 0) * 4, 8.5, 34), base); low = chest.copy(); low[:27] = 0; up = chest.copy(); up[28:] = 0
    neat(f); lay(f, 'torso/body', shear(low, la, 8.5, 34), base); neat(f); m = P(b.hip + b.u1 * 7.6); lay(f, 'torso/chest', shear(up, min(hi, 58), 8.5, 27), m); neat(f)
    f.layer('head/neck'); f.limb([P(b.top - b.cu * 2), P(b.neck + b.cu * 1)], [2.6, 2.6], 'skn', 2, mid=-1)


def blown(tuft, t, top, skull):
    """The tuft with its tip pushed t px aside. Each row touches the row under it."""
    o, under, drop = {}, [0], None
    for y in range(-1, -5, -1):
        row = {x + int(round(t * -y / 4)): c for (x, k), c in tuft.items() if k == y}
        if not row: continue
        off = min((u - x for x in row for u in under), key=abs); d = off - int(np.sign(off)) if abs(off) > 1 else 0
        row = {x + d: c for x, c in row.items()}; under = list(row)
        if drop is None: drop = min([w for u, w in skull if u - top[2] in row] or [top[0]]) - y - 1       # the root sits on the hair right under it
        o.update({(x + top[2], y + drop): c for x, c in row.items()})
    return o


def whole(cells):
    """The turned head without strands that came loose."""
    left, best = set(cells), set()
    while left:
        grow, got = [left.pop()], set()
        while grow:
            x, y = grow.pop(); got.add((x, y))
            for n in ((x + a, y + b) for a in (-1, 0, 1) for b in (-1, 0, 1)):
                if n in left: left.remove(n); grow.append(n)
        best = max(best, got, key=len)
    return {p: cells[p] for p in best}


def head(f, vw, nk, q, hc, P, b):
    if vw == 'side':
        hd = PL.parts(vw)[0]; skull, tuft = hd.copy(), {(x - 12, y - 4): hd[y, x] for y in range(4) for x in range(11, 15) if hd[y, x]}; skull[:4, 11:15] = 0
        if q['nod'] > 60: lay(f, 'head/head', whole(shear(hd, q['nod'], 8.5, 18.5)), nk); f.keep |= f.a > 0; return
        h = shear(skull, q['nod'], 8.5, 18.5); lay(f, 'head/head', h, nk); g = min(q['nod'], 34) * .22; top = min((w, abs(u - 4 - g), u) for u, w in h if abs(u - 4 - g) < 2); lay(f, 'head/tuft', blown(tuft, q.get('tuft', 0), top, h), nk); f.keep |= f.a > 0; return
    k = int(round(max(-1, q['nod'] / 11.5))); a = head_art(vw, k); cx = CX[vw]; c = P(hc)
    # the drawn head is 15 rows high about its middle: the crown and the chin both follow the skull's own middle
    y0 = c[1] + (8.5 if vw == 'front' else 8.5 - min(max(k, 0), 5) * .5 + max(0, q['lean'] - 20) * .07); tf = q.get('tuft', 0) * .5
    lay(f, 'head/head', {(int(math.floor(x + .5 - cx)) + (int(round(tf * (4 - y) / 4)) if y < 4 and k <= 1 else 0), y - 19): i for (y, x), i in np.ndenumerate(a) if i}, v(c[0], y0)); f.keep |= f.a > 0


HOE = Hoe2()
def legs(q):
    """Both feet stand on the ground unless they hop. The hips move sideways over them."""
    o = {}
    for sd, sg in (('l', -1), ('r', 1)):
        x, tip, hop = q['f' + sd]; t = math.radians(tip); fd = v(math.cos(t), 0, math.sin(t)); up = v(-math.sin(t), 0, math.cos(t)); Hp = v(q['hip'][0], q['hy'] + sg * HIP, 0)
        A = v(x, sg * (HIP + q['wide']), 0) + up * FT; A[2] += max(0, -min((A - up * FT + fd * u)[2] for u in (-3.4, 3.2, 6.2))); A = A - v(0, 0, q['hip'][1] - hop); d = A - Hp; L = np.linalg.norm(d)
        if L > TH + SH - .1: raise RuntimeError(f"{q['at']}: leg {sd} too short by {L - TH - SH + .1:.1f}")
        a = (TH * TH - SH * SH + L * L) / (2 * L); h = math.sqrt(max(TH * TH - a * a, 0)); u = d / L; n = unit(v(1, 0, 0) - u * u[0]); o[sd] = (Hp, Hp + u * a + n * h, A, fd, up)
    return o


class Hoe3(Hoe2):
    def frame(s, q):
        s.butt = q.get('butt', 2.7); return super().frame(q)
    def hands(s, q):
        h = super().hands(q)
        if q.get('free') is not None: h = dict(l=h['r'], r=np.asarray(q['free'], float))      # the left hand keeps the hoe
        return h


HOE = Hoe3()
MS = [40, 50, 60, 60, 50, 40, 30, 100, 40, 20, 40, 70, 50, 90, 40, 70, 70, 60]
TOP, HIT, FREE, RAISE = 7, 10, 14, (1, 2, 3, 4, 5)
T_HIT, T_FREE = sum(MS[:HIT]), sum(MS[:FREE])
KEYI = HIT
SPRAY = [(-110, -70, 0, 'lth1'), (-70, -125, 1, 'lth1'), (-30, -150, 1, 'lth2'), (15, -170, 1, 'lth1'), (45, -135, 0, 'lth1'), (75, -145, 1, 'lth1'), (110, -90, 1, 'lth2'), (140, -60, 0, 'lth1'), (-130, -40, 0, 'lth2'), (30, -100, 0, 'lth2'), (-50, -90, 0, 'lth1'), (95, -120, 0, 'lth1')]
CLODS = [(-70, -80, 1, 'lth1'), (-110, -50, 0, 'lth1'), (-20, -110, 1, 'lth2'), (25, -70, 1, 'lth1'), (-45, -125, 0, 'lth1'), (50, -95, 0, 'lth2')]


def aim(q, a, out, deep=1.4):
    """The hoe's direction at a degrees over level. None: the blade's edge in the soil. Never deeper than that."""
    def d(a): t = math.radians(a); return unit(v(math.cos(t), -out, math.sin(t)))
    def low(a): _, e, D, n, _ = HOE.frame({**q, 'd': d(a)}); return min((e + n * 6)[2], (e + D)[2])
    if a is not None and low(a) > -.6: return d(a)
    lo, hi = -89., 40.
    for _ in range(40): m = (lo + hi) / 2; lo, hi = (m, hi) if low(m) < -deep else (lo, m)
    return d(hi)


def over_reach(q, vw):
    b = Body(q); hd = HOE.hands(q); return {sd: float(np.linalg.norm(hd[sd] - (b.sh[sd] if vw != 'side' else lerp(b.top - b.cu * 2, b.sh[sd], .4))) - (UA + FA + 1.1)) for sd in 'lr'}


def settle(q, vw, g, pin=None):
    """Arms never stretch: where a hand cannot reach the handle, the handle comes to the hand. A stuck blade does not move: there the handle stands steeper."""
    q['r'] = np.asarray(q['r'], float); start = q['r'].copy(); hx = q['hip'][0]
    if pin is not None:
        for step_, a in ((x, y) for x in range(60) for y in range(0, 13, 2)):      # a little steeper first, then the hips come forward
            q['hip'] = (hx + step_ * .2, q['hip'][1])
            t = math.radians(g['hoe'] - a); q['d'] = unit(v(math.cos(t), -g['out'], math.sin(t))); q['r'] = pin - q['d'] * (HOE.length - q.get('butt', 2.7))
            if max(over_reach(q, vw).values()) <= .05: break
        q['moved'] = step_ * .2 + a / 100; return
    deep = 3.4 if q['stuck'] else 1.0; q['d'] = aim(q, g['hoe'], g['out'], deep)
    for _ in range(200):
        bad = 0; b = Body(q); hd = HOE.hands(q)
        for sd, o in over_reach(q, vw).items():
            S = b.sh[sd] if vw != 'side' else lerp(b.top - b.cu * 2, b.sh[sd], .4); T = hd[sd]
            if o > .05 and not (sd == 'r' and q.get('free') is not None): q['r'] = q['r'] + (S - T) / (o + UA + FA + 1.1) * o * .5; bad = 1
        q['d'] = aim(q, g['hoe'], g['out'], deep)
        if not bad: break
    q['moved'] = float(np.linalg.norm(q['r'] - start))


import pickle
