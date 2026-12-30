"""One picture of the walk or the run from one side. body5.py fills _p with the head, the chest with its skirt, and N with their rows."""
from rig import *
per = lambda d, vw: d[vw] if isinstance(d, dict) else d
HX = {}
for _n, _c in PAL.items(): HX.setdefault('%02X%02X%02X' % _c, IDX[_n])
HIPS = C['hips']; N = {}; _p = {}


def place(f, name, a, cx, dx, dy, sx=None):
    """Rows of a painted part. The last row stands on the ground; sx(row) shifts single rows."""
    f.layer(name); n = a.shape[0]
    for y, x in np.argwhere(a > 0):
        X = int(math.floor(x + .5 - cx + OX + dx + (sx(y) if sx else 0))); Y = y - n + OY + dy
        if 0 <= X < W and 0 <= Y < H: f.a[Y, X] = a[y, x]; f.keep[Y, X] = True


def drape(vw, a, q, P, o, cx):
    """A long coat below the hips spreads over the thighs: its back edge follows the rear knee, its front edge the forward one."""
    if 'skirt' not in C or vw in ('front', 'back'): return a
    y0, pad = C['skirt'], 14; w = a.shape[1]; b = np.zeros((a.shape[0], w + 2 * pad), a.dtype); b[:, pad:-pad] = a; k = [P(o + q['leg' + sd][1])[0] + cx for sd in 'lr']; lo, hi = min(k) - 3.2, max(k) + 3.2; low = np.flatnonzero(a.any(1)).max()
    for y in range(y0, low + 1):
        xs = np.flatnonzero(a[y]); l, r = xs[0], xs[-1] + 1; t = min((y - y0 + 1) / C.get('spread', 9.), 1.); L, R = l + (min(lo, l + .5) - l) * t, r + (max(hi, r - .5) - r) * t; b[y] = 0
        for X in range(int(round(L)), int(round(R))): x = min(int(l + (X + .5 - L) / (R - L) * (r - l)), r - 1); b[y, X + pad] = a[y, x] or a[y, xs[np.abs(xs - x).argmin()]]
    return b


def hang(vw, sd, sg, sh, u, w):
    """Away views use pump(). The other views use the clip's own swing."""
    return pump(vw, sd, sg, u, w) if vw in ('back', 'back34') else (u, w)


def lower(vw, sh, u, w, P):
    """cfg low: the shoulder sits this many rows lower in this view and the upper arm gets shorter. The elbow and the hand stay where the run and the stand
    put them, except where the swing would lift the elbow to the new shoulder: then elbow and hand come down with it, never more than the shoulder did."""
    d = C.get('low', {}).get(vw, 0)
    if not d: return sh, u, w
    s2 = sh - v(0, 0, d); e = sh + u * UA; e = e - v(0, 0, np.clip((5 if vw == 'back34' else 2) - (P(e) - P(s2))[1], 0, d)); return s2, (e - s2) / UA, w


def draw(vw, q):
    yaw = VIEWS[vw]; P, D = proj(yaw); f = Frame(); hd, bd = _p[vw]; n = N[vw]; hz = q['hz']; dz = int(round(HIPS - hz)); lean = GAIT['run']['lean']
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw)); o = v(0, 0, hz); away = vw in ('back', 'back34'); cx = C['cx'][vw]; cut = per(C['cut'], vw); hip = n - HIPS
    legs = []
    for sd, sg in (('l', -1), ('r', 1)): legs.append((D(q['leg' + sd][0]) + .5 * D(q['leg' + sd][2]) * (abs(s) > .5), sd, int(sg * c < -.1)))
    if vw != 'back34': legs.sort()
    SLIM[0] = vw in ('front', 'back') and vw in C.get('low', {}); tw = q['turn']; SR = C.get('shoulder', 7.4 if abs(s) > .9 else 7.8); SR += .3 * SLIM[0]; shz = hip - (cut + C.get('drop', 2.8)); arms = {}
    for sd, sg in (('l', -1), ('r', 1)):
        sh = o + v(lean * .8 - 1 - sg * SR * math.sin(tw), sg * SR * math.cos(tw), shz); u, w = hang(vw, sd, sg, sh, *q['arm' + sd]); full = P(sh + u * UA) - P(sh); sh, u, w = lower(vw, sh, u, w, P); (_, fore), (_, slv) = arm(f, 'arm_' + sd, sh, u, w, P, D, int(sg * c < -.1))
        if vw != 'side':
            elbow(slv, sh, u, w, P)
            if (not away or SLIM[0]) and np.hypot(*(P(sh + u * UA) - P(sh) if SLIM[0] else full)) < 6: slv.a[slv.a == IDX['sl3']] = IDX['sl1']      # an upper arm seen end on has no crease
        arms[sd] = [fore, slv]
        if vw == 'back' and SLIM[0]:      # the fist in front of the chest does not show over the lowered shoulder
            for _, k in fore.layers: k[PY < P(sh)[1] + 3] = 0
            on = slv.flat() > 0      # nor do the two corners of a fist whose middle is under the sleeve
            for k in [k for m, k in fore.layers if m.endswith('hand')]:
                for y in range(H):
                    xs = np.flatnonzero(k[y]); z = ~on[y, xs]
                    if len(xs) and z[0] and z[-1] and not z.all(): k[y, xs] = 0
    put = lambda *z: [add(f, k) for k in z]
    top = cut + 2; row = lambda y: lean * c * np.clip((hip - y) / (hip - top), 0, 1.25) + q['hem'] * C.get('sway', 1.) * np.clip((y - hip + 2) / 4, 0, 1 if n - y > 18 else 1.5) + q['roll'] * abs(s) * np.clip((hip - y) / (hip - top), 0, 1)
    if 'skirt' in C and abs(c) < .1: base_row = row; row = lambda y: base_row(y) + C.get('swing', 1.8) * q['swing'] * np.clip((y - C['skirt'] + 2) / 8, 0, 1)
    rigid = int(round(q['roll'] * abs(s) * .56 + lean * c * .56)); hx = int(round(row(cut - 2))); sink = per(C.get('sink', 0), vw); hy = dz + sink + (1 if s > .5 else 0)
    turn = (lambda y: rigid if y < hip - 1 else int(round(row(y)))) if vw == 'back' else (lambda y: int(round(row(y))))
    pad = 14 if 'skirt' in C and vw not in ('front', 'back') else 0; cloth = drape(vw, bd, q, P, o, cx)
    def seat():
        k = C.get('seat', 5.6 if abs(s) < .9 else 4.4); f.layer('hips/seat'); f.put(poly([P(o) + v(x, y) for x, y in ((-k, -6), (k, -6), (k - .5, 2), (.5 - k, 2))]), 'tr1')
    def body(): place(f, 'torso/body', cloth, cx + pad, 0, dz, turn)
    def neck():
        y0 = cut - n + (dz + sink if away else hy); f.layer('head/neck'); f.put(poly([v(hx + a, y0 + b) for a, b in ((-3 + c, 0), (3 + c, 0), (3 + c, 2), (-3 + c, 2))]) & ~(f.layers[-2][1] > 0), 'hd2')
    def head(): place(f, 'head/head', hd, cx, hx, dz + sink if away else hy, lambda y: int(round(q['tuft'] * C.get('tuft', 1.) * np.clip((5 - y) / 4, 0, 1) + (C.get('tail', 0) * q['tail'] * np.clip((y - cut + 2) / 5, 0, 1) if vw != 'front' else 0))))
    def walk():
        for _, sd, far in legs: z = Frame(); z.keep[:] = False; leg(z, 'leg_' + sd, q['leg' + sd], hz, P, D, far); add(f, z)
    l, r = arms['l'], arms['r']
    if vw == 'back': walk(); seat(); put(*l, *r); body(); neck(); head()
    elif vw == 'back34': put(*l); walk(); seat(); body(); neck(); under(f, r[0]); put(*r); head()
    elif vw == 'side': put(*l); walk(); seat(); body(); neck(); head(); put(*r)
    elif vw == 'front34': put(*l); walk(); seat(); body(); neck(); put(*r); head()
    else: walk(); seat(); body(); neck(); put(*l, *r); head()
    if vw != 'side': [tidy(f, k, dict(hand=2 if vw == 'back' else dict(l=3, r=4)[k] if away else 6, bracer=5)) for k in 'lr']
    return f


def frames():
    F = gait('run')
    for q in F:
        S = lambda p, k=1: math.cos(math.tau * (k * q['t'] - p))
        q['tuft'] = 1.4 * S(.35, 2); q['hem'] = 1.2 * S(.1, 2); q['roll'] = S(.12); q['tail'] = S(.45, 2) - .6; q['swing'] = S(.2)
    return F
