"""Limbs and layers of the figure. Space: f forward, r to his right, z up, in pixels. View angle: 0 faces screen right, 90 the viewer, -90 away."""
import json, math, sys, numpy as np
from raster import *
from PIL import Image
SE = .32      # how much a step toward the viewer moves down the picture


def unit(q): return q / max(np.linalg.norm(q), 1e-6)
HIP, TH, SH, FT = 3.6, 11.6, 10.4, 4.6      # half hip width, thigh, shin, ankle height
UA, FA = 8.4, 8.0


def proj(yaw):
    a = math.radians(yaw); c, s = math.cos(a), math.sin(a)
    return lambda q: v(q[0] * c - q[1] * s, -q[2] + (q[0] * s + q[1] * c) * SE), lambda q: q[0] * s + q[1] * c


def hull(P):
    P = sorted(map(tuple, P)); h = []
    for seq in (P, P[::-1]):
        b = []
        for p in seq:
            while len(b) > 1 and (b[-1][0] - b[-2][0]) * (p[1] - b[-2][1]) - (b[-1][1] - b[-2][1]) * (p[0] - b[-2][0]) <= 0: b.pop()
            b.append(p)
        h += b[:-1]
    return poly(h)


def leg(f, name, q, hz, P, D, far):
    """far: 0 near leg, 1 the leg behind, one tone darker."""
    Hp, K, A, fd, up = q; o = v(0, 0, hz); Hp, K, A = Hp + o, K + o, A + o; side = v(0, 1, 0); c = far
    B = lambda u, s, w: P(A - up * FT + fd * u + side * s + up * w)
    sole = [B(u, s, 0) for u, s in ((-3.6, -2), (-3.6, 2), (3, -3.2), (3, 3.2), (6.6, -2.3), (6.6, 2.3))]
    upper = [B(u, s, w) for u, s, w in ((-3.6, -2.2, 1), (-3.6, 2.2, 1), (-3.4, -2.6, 6), (-3.4, 2.6, 6), (2.4, -2.6, 6), (2.4, 2.6, 6), (3.4, -3.3, 1), (3.4, 3.3, 1), (3.6, -2.8, 3.6), (3.6, 2.8, 3.6), (6.8, -2.3, 1), (6.8, 2.3, 1), (6.2, -1.9, 2.4), (6.2, 1.9, 2.4))]
    seen = D(up) + up[2] * SE < -.22      # the sole faces the viewer
    f.layer(name + '/boot_foot')
    m = hull(upper); f.put(m, f'lth{1 + c}')
    toe = hull([B(u, s, w) for u, s, w in ((2, -2, 4.8), (2, 2, 4.8), (5.6, -1.6, 2.6), (5.6, 1.6, 2.6))])
    if not seen and D(fd) > -.3: f.tone(toe, f'lth{c}')
    sm = hull(sole)
    if seen:      # the sole faces the viewer: a dark face with a lighter arch, inside the boot's outline
        f.put(sm, 'lth3'); core = sm & shift(sm, 1, 0) & shift(sm, -1, 0) & shift(sm, 0, 1) & shift(sm, 0, -1); f.tone(core, 'lth2')
    else:      # one dark row under the boot
        u = (shift(m | sm, 0, 1) & ~(m | sm)) & (shift(sm, 0, 1) | shift(sm, 0, 2)); f.put(sm & ~m, f'lth{1 + c}'); f.put(u, 'lth3')
    a, b = P(K), P(A)
    for _ in range(3):      # no spurs one px wide
        z = f.a > 0; f.a[z & (sum(shift(z, *q).astype(int) for q in ((1, 0), (-1, 0), (0, 1), (0, -1))) <= 1)] = 0
    knee2 = P(lerp(K, A, .35)); f.layer(name + '/trousers'); f.limb([P(Hp), a, knee2], [4.6, 4.2, 3.4], 'trs', 1, mid=.62 if c else .3)
    s0, s1 = P(lerp(K, A, .3)), P(A - up * 1.); d = s1 - s0; L = np.hypot(*d); d = d / L if L > .6 else v(0, 1); n = v(-d[1], d[0]); n = n if n[0] > 0 else -n
    f.layer(name + '/boot_shin'); f.limb([s0, s1], [3.5, 3.3], 'lth', 1 + c, mid=.26)
    cf = hull([P(lerp(K, A, t) + v(math.cos(w) * 4.1, math.sin(w) * 4.1, 0)) for t in (.12, .42) for w in np.linspace(0, math.tau, 12, endpoint=False)]) if L < 4 else poly([s0 - n * 4.3 - d * 1.8, s0 + n * 4.3 - d * 1.8, s0 + n * 4.1 + d * 1.6, s0 - n * 4.1 + d * 1.6])
    f.put(cf, f'lth{c}'); w = (PX - s0[0]) * n[0] + (PY - s0[1]) * n[1]; f.tone(cf & (w > 2.2), f'lth{1 + c}')
    if L >= 4: f.tone(line(s0 - n * 3.6 + d * 2.6, s0 + n * 3.6 + d * 2.6), 'lth3')


FIST = ['.hkk.', 'hkkkj', 'kkkkj', '.jjj.']


def arm(f, name, sh, u, w, P, D, back, cloth='stl'):
    """Mail sleeve to the elbow, leather bracer, loose fist. back: 1 on the side turned from the viewer."""
    E_ = sh + u * UA; Hd = E_ + w * FA; s, e, h = P(sh), P(E_), P(Hd); d = h - e; L = max(np.hypot(*d), .1); d = d / L; n = v(-d[1], d[0])
    fore, slv = Frame(), Frame()
    fore.layer(name + '/bracer'); fore.limb([lerp(e, h, .05), lerp(e, h, .86)], [3.1, 2.6], 'lth', 1 + back, mid=.3)
    if L > 4: fore.tone(line(lerp(e, h, .84) - n * 3, lerp(e, h, .84) + n * 3), 'lth3')
    fore.layer(name + '/hand'); k = dict(h='skn1', k='skn2', j='skn3') if back else dict(h='skn0', k='skn1', j='skn2'); g = P(Hd + w * 1.3); fore.stamp(FIST, g[0] - 2.5, g[1] - 2, k, 'hkj')
    slv.layer(name + '/sleeve'); slv.limb([s, e, lerp(e, h, .2)], [4.2, 3.7, 3.3], cloth, 1 + back, hi=None if back else .93, mid=.26 if cloth == 'stl' else .42)
    c = lerp(s, e, .72); a = e - s; a = a / max(np.hypot(*a), .1); q = v(-a[1], a[0]); slv.tone(line(c - q * 1.2, c + q * 4), cloth + '3')
    return (D(E_ * .5 + Hd * .5), fore), (D(sh * .5 + E_ * .5), slv)


def reach(S, T, down=v(-.5, 0, -1)):
    """Upper arm and forearm directions for a hand held at T. The elbow hangs."""
    d = T - S; L = min(np.linalg.norm(d), UA + FA - .1); d = unit(d); a = (UA * UA - FA * FA + L * L) / (2 * L); h = math.sqrt(max(UA * UA - a * a, 0)); n = unit(down - d * (down @ d)); E_ = d * a + n * h
    return unit(E_), unit(d * L - E_)


def add(f, g): f.layers += g.layers; f.keep |= g.keep
