"""The figure from five sides. Limbs are drawn at the joints of a 3D run or walk, at one length and one width in every frame. Sizes and colors come from cfg.py.
Space: f forward, r to the right, z up, px. View angle: 0 faces screen right, 90 the viewer, -90 away.
joints.json holds the joints of two clips of the Universal Animation Library by Quaternius (CC0): Jog_Fwd_Loop and Walk_Loop."""
import json, math, numpy as np
from places import HERE
from raster import *
from cfg import C
SC = C.get('legs', 1.); AW, LW = C.get('armw', 1.), C.get('legw', 1.)
VIEWS = dict(front=90, front34=45, side=0, back34=-45, back=-90)
J = json.load(open(HERE / 'field_rig/joints.json')); LEN = {'Jog_Fwd_Loop': 28, 'Walk_Loop': 40}
SE = .32      # how much a step toward the viewer moves down the picture
S3 = lambda q: v(q[1], q[0], q[2]) * 34


def joint(clip, t, b):
    n = LEN.get(clip, 1); k = t * n; i = int(math.floor(k)); a = k - i
    return lerp(S3(J[f'{clip}_{i % n}'][b][0]), S3(J[f'{clip}_{(i + 1) % n}'][b][0]), a)


def unit(q): return q / max(np.linalg.norm(q), 1e-6)


GAIT = dict(run=dict(clip='Jog_Fwd_Loop', tuck=.5, stride=.70, arm=.62, lean=4., bob=.5, twist=.42, n=12, cycle=118., land=.03, duty=.21, x0=9.5, ease=.12),
            walk=dict(clip='Walk_Loop', knee=.78, stride=.92, arm=1.1, lean=1., bob=.6, twist=.6, n=12, cycle=48., land=.0, duty=.58, x0=13.5, ease=.12))
_c = (TH0 := (22 * SC + 4.6 * C.get('ankle', 1.)) / 26.6) ** C.get('reach', .75)
for _g in GAIT.values(): _g['duty'] *= TH0 / _c; _g['cycle'] *= _c; _g['x0'] *= TH0
GAIT['run']['lean'] = C.get('lean', 4.)
HIP, TH, SH, FT = C.get('hip', 3.6), 11.6 * SC, 10.4 * SC, 4.6 * C.get('ankle', 1.)      # half hip width, thigh, shin, ankle height
UA, FA = 8.4 * C.get('arms', 1.), 8.0 * C.get('arms', 1.)


def pitch(d): return math.atan2(d[0], -d[2])      # 0 hangs down, + forward
def seg(a, side=0.): return unit(v(math.sin(a), side, -math.cos(a)))


def skeleton(g, t):
    """Joints in px from the ground point under the hips."""
    G = GAIT[g]; c = G['clip']; o = {}; low = []
    for s, sg in (('l', -1), ('r', 1)):
        hip, knee, ank, ball = (joint(c, t, f'{b}_{s}') for b in ('thigh', 'calf', 'foot', 'ball'))
        a = pitch(knee - hip); k = pitch(ank - knee); ft = ball - ank; foot = math.atan2(ft[2], ft[0]) - math.atan2(-3.4, 5.6)      # 0 flat, - toes down
        # the ball bone lies on the ground when the foot is flat
        a2 = a * G['stride']; k2 = a2 + (k - a) * G.get('knee', 1.)
        H_ = v(0, sg * HIP, 0); K = H_ + TH * seg(a2, sg * .04); A = K + SH * seg(k2, -sg * .05); fd = v(math.cos(foot), 0, math.sin(foot)); up = v(-math.sin(foot), 0, math.cos(foot))
        o['leg' + s] = (H_, K, A, fd, up); low += [(A - up * FT + fd * u)[2] for u in (-3.4, 3.2, 6.2)]
    o['low'] = min(low)
    cl, cr = joint(c, t, 'upperarm_l'), joint(c, t, 'upperarm_r'); o['turn'] = math.atan2(cl[0] - cr[0], cr[1] - cl[1]) * G['twist']      # + left shoulder forward
    for s in 'lr':
        sh, el, ha = (joint(c, t, f'{b}_{s}') for b in ('upperarm', 'lowerarm', 'hand')); u, w = unit(el - sh), unit(ha - el); sg = 1 if s == 'r' else -1; tk = G.get('tuck', 1.); u = unit(u * v(G['arm'], tk, 1)); w = unit(w * v(1, tk if w[1] * sg > 0 else 1, 1)); o['arm' + s] = (u, w)
    return o


def gait(g):
    """All frames, with the planted foot on the ground and an even rise and fall in the air."""
    n = GAIT[g]['n']; m = 48; F = [skeleton(g, i / m) for i in range(m)]; gb = np.array([joint(GAIT[g]['clip'], i / m, 'pelvis')[2] for i in range(m)]); need = np.array([-q['low'] for q in F])
    raw = gb - gb.mean(); top = need.max() if g == 'walk' else None
    # a body height that follows the clip's bounce and never puts a foot under the ground
    base = max(need - raw * GAIT[g]['bob']); hz = base + raw * GAIT[g]['bob']
    out = []
    for i in range(n):
        k = i * m // n; q = F[k]; q['hz'] = hz[k]; q['t'] = i / n
        for sd, ph in (('l', 0.), ('r', .5)): q['leg' + sd] = plant(q['leg' + sd], hz[k], (i / n - ph - GAIT[g]['land']) % 1., GAIT[g])
        out.append(q)
    return out


def plant(q, hz, p, G):
    """While the foot is down (p from 0 to duty) its ball moves back at the ground's own speed. Near both ends the air path bends into that line. The knee follows."""
    H_, K, A, fd, up = q; d = G['duty']; sole = lambda A, fd, up: [A - up * FT + fd * u for u in (-3.4, 3.2, 6.2)]
    if p <= d: w, r = 1., p
    elif p < d + G['ease']: w, r = 1 - (p - d) / G['ease'], p
    elif p > 1 - G['ease']: w, r = 1 - (1 - p) / G['ease'], p - 1
    else: w, r = 0., 0.
    w = w * w * (3 - 2 * w); x = G['x0'] - G['cycle'] * np.clip(r, -.02, d + .02)
    at = math.atan2(fd[2], fd[0]); 
    if p <= d: at = np.clip(at, -.75 * max(0, (p / d - .55) / .45), .35 * max(0, 1 - p / d / .25))      # heel lands, foot lies flat, heel lifts
    fd = v(math.cos(at), 0, math.sin(at)); up = v(-math.sin(at), 0, math.cos(at)); S = sole(A, fd, up); low = min(b[2] for b in S) + hz
    A2 = A + v(x - S[1][0], 0, -low); A = lerp(A, A2, w); low = min(b[2] for b in sole(A, fd, up)) + hz; A[2] += max(0, -low)
    dv = A - H_; L = np.linalg.norm(dv); t, s_ = TH, SH
    if L > t + s_ - .1: kk = (L + .1) / (t + s_); t *= kk; s_ *= kk
    a = (t * t - s_ * s_ + L * L) / (2 * L); h = math.sqrt(max(t * t - a * a, 0)); u = dv / L; f = v(1, 0, 0) - u * u[0]; f = f / np.linalg.norm(f)
    q = (H_, H_ + u * a + f * h, A, fd, up); return q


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
    m = hull(upper); f.put(m, f'bo{1 + c}')
    toe = hull([B(u, s, w) for u, s, w in ((2, -2, 4.8), (2, 2, 4.8), (5.6, -1.6, 2.6), (5.6, 1.6, 2.6))])
    if not seen and D(fd) > -.3: f.tone(toe, f'bo{c}')
    sm = hull(sole)
    if seen:      # the sole faces the viewer: a dark face with a lighter arch, inside the boot's outline
        f.put(sm, 'bo3'); core = sm & shift(sm, 1, 0) & shift(sm, -1, 0) & shift(sm, 0, 1) & shift(sm, 0, -1); f.tone(core, 'bo2')
    else:      # one dark row under the boot
        u = (shift(m | sm, 0, 1) & ~(m | sm)) & (shift(sm, 0, 1) | shift(sm, 0, 2)); f.put(sm & ~m, f'bo{1 + c}'); f.put(u, 'bo3')
    a, b = P(K), P(A)
    for _ in range(3):      # no spurs one px wide
        z = f.a > 0; f.a[z & (sum(shift(z, *q).astype(int) for q in ((1, 0), (-1, 0), (0, 1), (0, -1))) <= 1)] = 0
    knee2 = P(lerp(K, A, .35)); f.layer(name + '/trousers'); f.limb([P(Hp), a, knee2], [4.6 * LW, 4.2 * LW, 3.4 * LW], 'tr', 1, mid=.62 if c else .3)
    s0, s1 = P(lerp(K, A, .3)), P(A - up * 1.); d = s1 - s0; L = np.hypot(*d); d = d / L if L > .6 else v(0, 1); n = v(-d[1], d[0]); n = n if n[0] > 0 else -n
    f.layer(name + '/boot_shin'); f.limb([s0, s1], [3.5 * LW, 3.3 * LW], 'bo', 1 + c, mid=.26)
    cf = hull([P(lerp(K, A, t) + v(math.cos(w) * 4.1 * LW, math.sin(w) * 4.1 * LW, 0)) for t in (.12, .42) for w in np.linspace(0, math.tau, 12, endpoint=False)]) if L < 4 else poly([s0 - n * 4.3 * LW - d * 1.8, s0 + n * 4.3 * LW - d * 1.8, s0 + n * 4.1 * LW + d * 1.6, s0 - n * 4.1 * LW + d * 1.6])
    f.put(cf, f'cu{c}'); w = (PX - s0[0]) * n[0] + (PY - s0[1]) * n[1]; f.tone(cf & (w > 2.2), f'cu{1 + c}')
    if L >= 4: f.tone(line(s0 - n * 3.6 + d * 2.6, s0 + n * 3.6 + d * 2.6), 'bo3')


FIST = ['.hkk.', 'hkkkj', 'kkkkj', '.jjj.']


SLIM = [False]      # hero.draw sets this for a front view with a lowered shoulder: the shoulder is a little narrower and rounder


def arm(f, name, sh, u, w, P, D, back, cloth='sl'):
    """Mail sleeve to the elbow, leather bracer, loose fist. back: 1 on the side turned from the viewer."""
    E_ = sh + u * UA; Hd = E_ + w * FA; s, e, h = P(sh), P(E_), P(Hd); d = h - e; L = max(np.hypot(*d), .1); d = d / L; n = v(-d[1], d[0])
    fore, slv = Frame(), Frame()
    fore.layer(name + '/bracer'); fore.limb([lerp(e, h, .05), lerp(e, h, .86)], [3.1 * AW, 2.6 * AW], 'br', 1 + back, mid=.3)
    if L > 4: fore.tone(line(lerp(e, h, .84) - n * 3, lerp(e, h, .84) + n * 3), 'br3')
    fore.layer(name + '/hand'); k = dict(h='hd1', k='hd2', j='hd3') if back else dict(h='hd0', k='hd1', j='hd2'); g = P(Hd + w * 1.3); fore.stamp(FIST, g[0] - 2.5, g[1] - 2, k, 'hkj')
    slv.layer(name + '/sleeve'); slv.limb([s, e, lerp(e, h, .2)], [(3.8 if SLIM[0] else 4.2) * AW, 3.7 * AW, 3.3 * AW], cloth, 1 + back, hi=None if back else .93, mid=.26 if cloth == 'sl' else .42)
    c = lerp(s, e, .72); a = e - s; a = a / max(np.hypot(*a), .1); q = v(-a[1], a[0]); slv.tone(line(c - q * 1.2, c + q * 4), cloth + '3')
    if SLIM[0] and 'bare' in C and a[1] > .85: a = v(0, 1)      # a lowered shoulder: the sleeve ends in a level hem
    if 'bare' in C: m, val = tube([lerp(s, e, C['bare']), lerp(e, h, .25)], [4.3 * AW, 3.6 * AW]); slv.tone(m & (((PX - s[0]) * a[0] + (PY - s[1]) * a[1]) > max(C['bare'] * np.hypot(*(e - s)), 3.4 * AW)), 'hd2' if back else 'hd1')      # the sleeve ends above the elbow
    return (D(E_ * .5 + Hd * .5), fore), (D(sh * .5 + E_ * .5), slv)


FOLD = dict(back=.62, back34=.85)      # radians: how far the forearm folds forward of straight down


def fold(vw, w):
    """From behind: a shorter, eased forward swing. The hand hangs below the sleeve in every frame instead of going up behind it."""
    k = math.atan2(w[0], -w[2]); r = math.hypot(w[0], w[2]); L = FOLD[vw]
    if k > 0 or k < -2.6: k = L * math.tanh((k % math.tau) / L)
    return v(math.sin(k) * r, w[1], -math.cos(k) * r)


def splay(sh, u, w, sg, out=10.6):
    """From straight behind, the hand swings beside the hip and never across it."""
    r = (sh + u * UA)[1] * sg; need = (out - r) / FA; k = max(w[1] * sg, min(need, .75)); rest = v(w[0], 0, w[2]); L = np.linalg.norm(rest)
    return rest / max(L, 1e-6) * math.sqrt(max(1 - k * k, 0)) + v(0, sg * k, 0)


# Seen from behind: how far the elbow and the forearm lean out from the ribs at the back and at the front of the swing (sine of the angle).
PUMP = {('back', 'l'): (.60, .20, -.14, .02), ('back', 'r'): (.60, .20, -.14, .02), ('back34', 'l'): (.50, .20, -.05, -.10), ('back34', 'r'): (.18, .12, -.06, .04)}
LIFT = math.radians(24)      # the forearm rises this much more at the front of the swing, so the fist comes up to the chest
HANG = dict(back=.3, back34=.2)      # halfway through the swing the forearm hangs this much straighter, so the fist slides under the cuff over two or three frames


def pump(vw, sd, sg, u, w):
    """From behind: the forward and backward swing is the side run's own. The elbow lifts away from the ribs as it goes back and closes on them
    as it comes forward, once per stride, so the hand travels up and down one path and not from side to side."""
    ub, uf, wb, wf = PUMP[vw, sd]; k = np.clip((math.degrees(pitch(u)) + 70) / 75, 0, 1); k = k * k * (3 - 2 * k)
    lay = lambda d, o, m=1., up=0.: (lambda a: v(math.sin(a) * math.sqrt(1 - o * o), sg * o, -math.cos(a) * math.sqrt(1 - o * o)))(pitch(d) * m + up)
    return lay(u, ub + (uf - ub) * k), lay(w, wb + (wf - wb) * k, 1 - HANG[vw] * 4 * k * (1 - k), LIFT * k * k)


def elbow(sl, sh, u, w, P):
    """From behind: end the sleeve just past the elbow, so the bracer shows below it in every frame, and drop spurs one px wide."""
    e, h = P(sh + u * UA), P(sh + u * UA + w * FA); d = h - e; L = np.hypot(*d); a = sl.a
    upper, _ = tube([P(sh), e], [4.2 * AW, 3.7 * AW])
    if L > 1: d = d / L; a[((PX - e[0]) * d[0] + (PY - e[1]) * d[1] > 1.6) & ~upper] = 0
    for _ in range(2):
        z = a > 0; a[z & (sum(shift(z, *q).astype(int) for q in ((1, 0), (-1, 0), (0, 1), (0, -1))) <= 1)] = 0


def tidy(f, arms='lr', small=dict(hand=6, bracer=5)):
    """Hands and bracers that show only a few pixels past what covers them are hidden whole."""
    for part in ('hand', 'bracer'):
        cover = np.zeros((H, W), bool)
        for name, a in f.layers[::-1]:
            m = a > 0
            if name[:5] in ['arm_' + k for k in arms] and name.endswith(part) and (m & ~cover).sum() < small[part]: a[:] = 0
            else: cover |= m


def under(f, fore):
    """One darker pixel row on the coat around the near bracer, so leather reads against leather."""
    m = [a for n, a in fore.layers if n.endswith('bracer')][0] > 0; e = (shift(m, -1, 0) | shift(m, 1, 0) | shift(m, 0, 1)) & ~m
    for n, a in f.layers:
        if n == 'torso/body': a[e] = DOWNIDX[a[e]]


def add(f, g): f.layers += g.layers; f.keep |= g.keep
