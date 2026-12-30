"""Steel scale mail and full plate. Sets scale3 and plate3; use(SET), draw(kind, pose, off).
Bending parts keep the outline of the arm and the leg and take the bands of light, laid along each bone.
Rigid parts (shoulder cap, elbow, knee, chest) are placed on their joint and turn whole. The scales are laid in rows across the bone or the skirt half."""
from armor5 import *
import raster
STEEL6 = 'E6E8E1 BFC4C2 979C9E 6F757B 4C515A 30333C'.split()
for k_, c_ in enumerate(STEEL6):
    n_ = f'stm{k_}'; SLOT6[n_] = 64 + len(SLOT6); HEX6[SLOT6[n_]] = c_; raster.NAMES.append(n_); raster.IDX[n_] = len(raster.NAMES) - 1
raster.DOWNIDX = np.concatenate([raster.DOWNIDX, np.arange(len(raster.DOWNIDX), len(raster.NAMES), dtype=raster.DOWNIDX.dtype)]); heroes.DOWNIDX = raster.DOWNIDX; F5.FAM.update(SLOT6)
ST = np.array([IDX[f'stm{j}'] for j in range(6)]); LT = np.array([-.5, -.85]); LT = LT / np.hypot(*LT)
CH7 = {}      # rows 22 to 38, columns 26 to 39 of the body
CH7['plate3'] = '''
...nNnnnN.....
..22Nnnn3.....
.32222N33344..
332211122344..
3322100122344.
3322100122344.
3322100122344.
433211122344..
.43321122344..
.3322112334...
.3322122334...
.4332223344...
.5443333445...
.4332222334...
.eeeeeeegef...
.FFFFFFFGFF...
.bbbbbbcccc...
'''
CH7['scale3'] = '''
...eeeeef.....
..eeeeefff....
.deeeeeffff3..
3deeeeeff3334.
32deeeff33344.
2211122233344.
2210012233334.
4424442444344.
2221122233344.
2221122233334.
.222222223334.
.24442444344..
.22222233334..
.22222233334..
.eeeeeeegef...
.FFFFFFFGFF...
.22222233334..
'''


# the skirt over standing legs is one typed piece: it starts under the belt, 28 pixels above the ground, column 0 is 12 left of the middle of the body
STAND = {}
STAND['scale3'] = '''
....222222223333333333444..
....222222223333333333444..
...2211112223333333333444..
...2211112223333333333444..
..22111122223333333333344..
.221001122223333333333444..
.444111222245553333333355..
.22224442442K333555355544..
.22222222223K3333333333444.
222211122223K3333333333444.
442222222244K5533333333455.
222444244422K3355535553444.
KK222222223KKK3333333334KK.
__KKKKKKKK_____KKKKKKKK____
'''.replace(' ', '')
STAND['plate3'] = '''
....GggggggdggdggddddddD...
....GggggggdggdggddddddD...
...GGggggggdggdggddddddD...
...GGgggggddggdggddddddD...
..GGgggggggdDggdgdddddddD..
.GGggggdgggdDggdggddgdddd..
.GggggddggdDDgddggddgdddD..
.GgggddgggdDDgddgdddDdddDD.
.GgggddgggdDDgddgdddDdddDD.
.ddddddddD___DDDDDDDDDDD___
'''


def standing(f, name):
    """Paint the typed skirt when both feet stand in the shipped stance. False when the legs move."""
    if POSE.get('walk') or 'leg_near' in f.J or 'leg_far' in f.J or at(f, 'torso_hips/kick_skirt') is not None or not any(m.startswith('leg_near/') for m, _ in f.layers): return False
    b = POSE['body']; C7 = dict(L=IDX['lth1'], l=IDX['lth2'], K=IDX['lth3'], s=IDX['trm0'], m=IDX['trm1'], G=Q[13], g=Q[14], d=Q[15], D=Q[16]); oy, ox = np.argwhere((np.abs(PY + 27.5 - b[1]) < .5) & (np.abs(PX + 11.5 - b[0] + 1) < .5))[0]
    def paint(g):
        for y, r in enumerate(STAND[name].strip('\n').split('\n')):
            assert len(r) == 27, (name, y, len(r))
            for x, k in enumerate(r):
                if k not in '._': g.a[oy + y, ox + x] = ST[int(k)] if k.isdigit() else C7[k]
        g.keep |= g.a > 0
    put_in(f, 'torso_hips/tunic_skirt', paint); return True


def chest7(name):
    o = np.zeros((72, 64), np.uint8)
    for y, r in enumerate(CH7[name].strip('\n').split('\n'), 22):
        for x, k in enumerate(r, 26):
            if k != '.': o[y, x] = ST[int(k)] if k.isdigit() else IDX[C_ALL[k]] if k in 'gG' else Q[OLD[k]]
    return o


def tones(g, m, t): g.a[m] = ST[np.clip(np.round(t).astype(int), 0, 5)][m]; g.keep |= m
BANDS = np.array([.13, .42, .62, .8, .95])
def band(q, far=0): return np.array([2, 1, 2, 3, 4, 4])[np.digitize(q, BANDS)] + far      # from the lit side to the dark side
def ball(c, r, far=0, spot=True):
    """A round plate: how much a point of it turns to the light."""
    x, y = (PX - c[0]) / r, (PY - c[1]) / r; l = x * LT[0] + y * LT[1]; hot = (x + .3) ** 2 + (y + .4) ** 2 < .055
    return np.where(hot & spot & (not far), 0, np.array([4, 3, 2, 1])[np.digitize(l, (-.62, -.25, .15))]) + far


def across(m, B):
    """0 on the lit edge of the part to 1 on the dark edge, measured on the outline itself; and the place along the bone."""
    x, y = PX - B.a[0], PY - B.a[1]; t = x * B.u[0] + y * B.u[1]; w = B.w if B.w @ LT > 0 else -B.w; c = -(x * w[0] + y * w[1]); T = np.round(t).astype(int); lo, hi = {}, {}
    for k in np.unique(T[m]): z = c[m & (T == k)]; lo[k], hi[k] = z.min(), z.max()
    q = np.zeros_like(t)
    for k in lo:
        near = [j for j in range(k - 2, k + 3) if j in lo]; a, b = np.mean([lo[j] for j in near]), np.mean([hi[j] for j in near]); z = m & (T == k); q[z] = np.clip((c[z] - a) / max(b - a, 3), 0, 1)
    return q, t, c


def seg(a, b):
    d = b - a; t = np.clip(((PX - a[0]) * d[0] + (PY - a[1]) * d[1]) / max(d @ d, 1e-6), 0, 1); return np.hypot(PX - a[0] - t * d[0], PY - a[1] - t * d[1])
def union(f, names): return np.logical_or.reduce([np.zeros((H, W), bool)] + [a > 0 for n, a in f.layers if n in names])
def outward(a, j, b, flat=None):
    o = 2 * j - a - b; q = np.hypot(*o); return o / q if q > 2.2 else flat
def bent(f, name, clear, paint): put_in(f, name, paint, clear)


def hang(g): return float(np.interp(abs(g), (15, 60), (.4, .85)))      # a skirt half hangs, and follows the thigh only when the leg goes far
def belt(g, m, d, u):
    if u[1] > .8: g.tone(m & (d < 1), 'lth2')


# ---- plate
def plate_arm(f, n, far):
    s, e, h = f.J[n]; k = int(far); M = union(f, (n + '/sleeve', n + '/bracer')); A, D = Bone(s, e), Bone(e, h); up = seg(s, e) <= seg(e, h); K = cap(s, e, far); body = union(f, ('torso_front/tunic_chest',))
    def paint(g):
        a, b = M & up, M & ~up
        for m, B, end in ((a, A, None), (b, D, D.n - 1.2)):
            if not m.any(): continue
            q, t, c = across(m, B); z = band(q, k)
            if end: z = z + (np.abs(t - end) < .5)
            tones(g, m, z)
        o = outward(s, e, h, A.w if A.w @ v(-1, .3) > 0 else -A.w); c = e + o * .6; r = np.hypot(PX - c[0], PY - c[1]); inn = e - o * 3.2
        if np.hypot(*(2 * e - s - h)) > 4: g.a[(np.hypot(PX - inn[0], PY - inn[1]) < 1) & M] = ST[5]
        cop = M & (r < 3.3); rim = M & (r >= 3.3) & (r < 4.3); g.a[rim] = ST[np.clip(np.searchsorted(ST, g.a[rim]) + 1, 0, 5)]; tones(g, cop, ball(c, 3.6, k))
        room = M | body | shift(M, 0, -1) & (PY < s[1]); lame = poly([K(1.4, -4.4), K(2.4, 0), K(1.4, 4.4), K(4.6, 4.6), K(5.6, 0), K(4.6, -4.6)]) & room; dome = blob([K(-4.4, -2), K(-4.4, 2), K(-1.8, 4), K(1.6, 4.4), K(2.6, 0), K(1.6, -4.4), K(-1.8, -4)]) & room
        low = shift(lame, int(round(A.u[0])), int(round(A.u[1]))) & ~lame & ~dome & (g.a > 0); g.a[low] = ST[3 + k]
        q, t, c = across(lame, Bone(K(0, 0), K(5, 0))); tones(g, lame, band(q, k) + (q > .5)); tones(g, dome, ball(K(-.6, 0), 4.9, k)); g.a[dome & shift(lame & ~dome, -int(round(A.u[0])), -int(round(A.u[1])))] = ST[3 + k]
    bent(f, n + '/sleeve', (n + '/bracer',), paint)
    recolor(f, lambda m: m.startswith(n) and m.endswith('fist'), {f'skn{j}': f'stm{(0, 1, 2, 3)[j] if not far else (2, 2, 3, 4)[j]}' for j in range(4)})


def plate_legs(f):
    whole = POSE.get('walk') or not any(m in f.J for m in ('leg_near', 'leg_far')) or not any(m.startswith(('leg_near/', 'kick_near/')) for m, _ in f.layers)
    own = np.isin(np.arange(len(raster.NAMES)), [IDX[f'{r}{j}'] for r, c in (('trs', 3), ('lth', 4)) for j in range(c)])
    for n, pre, far, (hip, kn, an) in legs_(f):
        k = int(far); hip, kn, an = (np.asarray(q, float) for q in (hip, kn, an)); L = [i for i, (m, _) in enumerate(f.layers) if m.startswith(pre)]
        if not L: continue
        foot = [i for i in L if f.layers[i][0].endswith('boot_foot')]; M = np.logical_or.reduce([own[f.layers[i][1]] for i in L if whole or i not in foot]) if len(L) > len(foot) else own[f.layers[L[0]][1]]
        z = np.zeros((H, W))
        if whole:
            sole = np.logical_or.reduce([f.layers[i][1] == IDX['lth3'] for i in L]) & (PY > -2); mid = PY[M].min() * .47
            for y in np.unique(PY[M]):
                r = M & (PY == y); x = PX[r]; q = (PX - x.min()) / max(x.max() - x.min(), 3); z[r] = band(q, k)[r]
            for y, d in ((-14, 1), (-9, 1), (-3, 1)): z[M & (np.round(PY - y - .5) == 0)] += d
            for y in (-13, -12, -11, -10): r = M & (np.round(PY - y - .5) == 0); z[r] = np.where(z[r] == 1 + k, k if y == -12 else 1 + k, z[r])
            z[sole] = 5
        else:
            up = seg(hip, kn) <= seg(kn, an)
            for m, a, b in ((M & up, hip, kn), (M & ~up, kn, an)):
                if m.any(): B = Bone(a, b); q, t, c = across(m, B); z = np.where(m, band(q, k) + ((np.abs(t - B.n + .6) < .5) & (a is kn)), z)
            T_ = Bone(hip, kn); fw = T_.w if T_.w[0] > 0 else -T_.w; o = outward(hip, kn, an, fw); c = kn + o * .7; r = np.hypot(PX - c[0], PY - c[1]); back = kn - o * 4.2
            z = np.where(M & (r >= 4) & (r < 5), np.minimum(z + 1, 5), z); z = np.where(M & (np.hypot(PX - back[0], PY - back[1]) < 1.6), 5, z); z = np.where(M & (r < 4), ball(c, 4.4, k), z)
        for i in L:
            nm, a = f.layers[i]; a = a.copy(); m = own[a]
            if i in foot and not whole: t = np.zeros_like(a); [t.__setitem__(a == IDX[f'lth{j}'], ST[min((1, 2, 3, 5)[j] + (k if j < 3 else 0), 5)]) for j in range(4)]; a[m] = t[m]
            else: m &= M; a[m] = ST[np.clip(z, 0, 5).astype(int)][m]
            f.layers[i] = (nm, a)


def plate3(f):
    for n, far in limbs(f): plate_arm(f, n, far)
    plate_legs(f)
    recolor(f, lambda m: m.endswith('trousers_seat'), dict(trs0='stm4', trs1='stm4', trs2='stm5'))
    def shade(g, m, u, k):
        p = v(-u[1], u[0]); p = p if p @ LT < 0 else -p; w = PX * p[0] + PY * p[1]; q = (w - w[m].min()) / max(np.ptp(w[m]), 1)
        g.put(m, f'q{14 + k}_0'); g.tone(m & (q > .78), f'q{15 + k}_0'); s = PX * u[0] + PY * u[1]; d = s - s[m].min(); g.tone(m & (np.abs(q - .42) < .045) & (d > 2.4), f'q{15 + k}_0')
        if not k: g.tone(m & (q < .14), 'q13_0')
        belt(g, m, d, u)
    if not standing(f, 'plate3'): panels(f, 8.4, 1.6, shade, None, back='q16_0', follow=hang)
    gap7(f)


# ---- scale mail
def near_axis(u):
    """Rows on a part that is nearly upright or level lie straight, a small tilt would only roughen them."""
    k = int(abs(u[1]) > abs(u[0])); return np.array([(0., 1.), (1., 0.)][1 - k]) * np.sign(u[k]) if abs(u[1 - k]) < .36 else u
def lay(g, m, t, c, z):
    """Rows of scales, three wide, each row half a scale over. Only the lower edge of each scale is dark, with a light pixel between two; full outlines turn to noise at this size. t runs down the rows, c across them, z is the tone of the smooth form."""
    t, c = np.floor(t).astype(int) + 40, np.round(c).astype(int) + 80; r, j = t // 4, t % 4; i = (c + (r % 2) * 2) % 4; e = ((j == 3) & (i < 3)); tones(g, m, np.where(e, np.where(z > 2, 5, 4), z))


def scale_sleeve(f, n, far):
    s, e, h = f.J[n]; k = int(far); layer = f.layers[at(f, n + '/sleeve')][1]; up = seg(s, e) <= seg(e, h) + .5; A = Bone(s, e); M = (layer > 0) & up; L = A.n * .78
    if not M.any(): return
    q, t, c = across(M, A); z = np.array([2, 2, 2, 3, 3, 4])[np.digitize(q, BANDS)] + k; mid = c - np.median(c[M]); hot = (t < 2) & (q > .1) & (q < .5) & (t > -4)
    if not far: z = np.where(hot, 1, z); z = np.where((t > -2.5) & (t < .5) & (q > .2) & (q < .4), 0, z)
    w = near_axis(A.u); t = (PX - s[0]) * w[0] + (PY - s[1]) * w[1]; c = (PX - s[0]) * -w[1] + (PY - s[1]) * w[0]; mid = c - np.median(c[M])
    d = t - (1 - (2 * q - 1) ** 2) * 1.2      # rows bend round the arm
    m = M & (d < L); i_ = (np.round(mid).astype(int) + 80) % 4; m &= ~((d > L - 1) & (i_ == 3))
    def paint(g): lay(g, m, d - L, mid, z)
    insert(f, n + '/sleeve', n + '/scales', paint); a = f.layers[at(f, n + '/sleeve')][1]; u = (shift(m, int(round(A.u[0])), int(round(A.u[1]))) | shift(m, 0, 1)) & ~m & (a > 0); a[u] = Q[16]


def scale3(f):
    for n, far in limbs(f): scale_sleeve(f, n, far)
    def shade(g, m, u, k):
        u = near_axis(u); p = v(-u[1], u[0]); p = p if p @ LT < 0 else -p; s = PX * u[0] + PY * u[1]; x = PX * p[0] + PY * p[1]; q = (x - x[m].min()) / max(np.ptp(x[m]), 1); d = s - s[m].min()
        z = np.array([2, 3, 4])[np.digitize(q, (.58, .9))] if not k else np.array([2, 3, 4])[np.digitize(q, (.3, .8))]; z = np.where((q > .08) & (q < .42) & (d < 5) & (d > .5) & (k == 0), 1, z)
        lay(g, m, d - (1 - (2 * q - 1) ** 2) * 1.3, x - np.median(x[m]), z); hem = m & ~shift(m, -int(round(u[0] * 1.3)), -int(round(u[1] * 1.3))); g.tone(hem, 'lth3'); belt(g, m, d, u)
    if not standing(f, 'scale3'): panels(f, 11.4, 3.4, shade, None, back='lth3', follow=hang)
    gap7(f)


def gap7(f):
    """The dark gap beside the near arm."""
    m = np.logical_or.reduce([a > 0 for n, a in f.layers if n.startswith('arm_near')]); e = (shift(m, 1, 0) | shift(m, 0, 1)) & ~m
    for n, a in f.layers:
        if n.startswith(('torso', 'leg_', 'kick')) or n.startswith('arm_far') and not n.endswith('fist'):
            a[e & np.isin(a, ST)] = ST[5]; a[e & np.isin(a, [Q[j] for j in (13, 14, 15)])] = Q[16]


SETS_.update(plate3=dict(paint=plate3, chest=chest7('plate3'), SL=F5.SL, BR=F5.BR), scale3=dict(paint=scale3, chest=chest7('scale3'), SL=MAIN, BR=LEATHER))
