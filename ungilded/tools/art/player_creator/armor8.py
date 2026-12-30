"""The other five looks: pad3 (padded), hide3, mail3, breast3 (breastplate), half3 (half plate), on the helpers of armor7.py. use(SET), draw(kind, pose, off).
The standing skirt is typed, the moving one takes the same marks along each skirt half. Every look keeps the outline of the jerkin within a pixel or two."""
from armor7 import *
import armor7 as V7, raster
RAMP8 = dict(mal='C6C7BF 9D9E9A 727575 5B5D5E 454747 302F31', tan='BC9460 94703F 6C4F30 45321F', fur='E6D6B4 BFA67E 8C7050 5A4634')      # mal: Aldric's mail sleeve with one step more at each end
for r_, s_ in RAMP8.items():
    for k_, c_ in enumerate(s_.split()): n_ = f'{r_}{k_}'; SLOT6[n_] = 64 + len(SLOT6); HEX6[SLOT6[n_]] = c_; raster.NAMES.append(n_); raster.IDX[n_] = len(raster.NAMES) - 1
raster.DOWNIDX = np.concatenate([raster.DOWNIDX, np.arange(len(raster.DOWNIDX), len(raster.NAMES), dtype=raster.DOWNIDX.dtype)]); heroes.DOWNIDX = raster.DOWNIDX; F5.FAM.update(SLOT6)
MAL, TAN, FUR = (np.array([IDX[f'{r}{j}'] for j in range(n)]) for r, n in (('mal', 6), ('tan', 4), ('fur', 4)))
CLO = np.array([Q[k] for k in MAIN]); TWO_ = np.array([Q[k] for k in SECOND]); DIG = dict(mail3=MAL, hide3=TAN, half3=ST, breast3=ST, pad3=CLO)
KEYS = {**{k: Q[x] for k, x in OLD.items()}, 'K': IDX['lth3'], 'w': FUR[0], 'x': FUR[1], 'y': FUR[2], 'z': FUR[3]}
CH8 = {}      # rows 22 to 38, columns 26 to 39 of the body
CH8['breast3'] = CH7['plate3']; CH8['half3'] = CH7['plate3']
CH8['mail3'] = '''
...nNnnnN.....
..1nNnnN2.....
.111NnN2222...
1111122222333.
1112222332333.
1122232222334.
1122222222333.
2223222332333.
.22222222334..
.2222322233...
.2222222333...
.2322233233...
.2222222333...
.3333333444...
.eeeeeeegef...
.FFFFFFFGFF...
.2222222333...
'''
CH8['pad3'] = '''
...nnnnnN.....
..bnnnnnNc....
.abbNNNNcCcc..
abbcbbbcNcCcc.
abbcbbbcncCcc.
abbcbbbcNcCcc.
abbcbbbccccCc.
bbccbbbcNcCcC.
.bbcbbbcncCc..
.bbcbbbcNcCc..
.bbcbbbccccC..
.bbcbbbcNcCc..
.bbcbbccncC...
.bccbbccNcC...
.eeeeeeegef...
.FFFFFFFGFF...
.bbcbbbcccC...
'''
CH8['hide3'] = '''
...wxxxxy.....
.wwxxxxyyy....
wwxwxxyxyyzz..
wxxxxyxxyyyzz.
xxyxxxyxyzyzz.
yx1yxy1yz2z33.
z11z1z11z2z23.
111111122222..
.11111122222..
.111111K2222..
.11111K1K222..
.111111K222...
.11111K1K22...
.2111112222...
.eeeeeeegef...
.FFFFFFFGFF...
.1111122222...
'''
ST8 = {}      # the skirt over standing legs, see STAND of armor7.py
ST8['mail3'] = '''
....11122222222333333334
....11122222222333333334
...1112223322223343333344
...1112222222222333333344
..11122222223322333443344
..11222332222222333333344
..11222222222222334333344
.1122222223322223333334444
.1122332222222223343333344
.1122222222332223333443344
.1222222222222223333333344
.2222332222222233344333344
.3.223.222.323.333.343.434
...3...2...3...3...4...4
'''
ST8['half3'] = '''
....011222223333333334445
....112222333333333444445
...3333333333444444444444
...0112222223333333334445
..11222223333333333444455
..333333333334444444444445
..01122222235333333334445
.112222223335433333344455
.333333333345444444444455
.GgggggdggdD_gdgddddddddD
.dddddddddD__DDDDDDDDDDD
'''
ST8['hide3'] = '''
....0111111112222222223
....0111111112222222223
...00111111113222222223
...01111121113222232222
..001111121113222232223
..011111121113222232223
..011111121113222232223
.0111111211113222232222
.11111122111132223322223
.1211122111213222232222
.xx2xxx2xxx2yyy3yyy3yyz
xxxxyxxxyxxyyyyzyyyzyyzz
.y.yy.yy.zy..zz.zz.zz.z
'''
def digits(name, k): return DIG[name][min(int(k), len(DIG[name]) - 1)]


def standing8(f, name):
    if POSE.get('walk') or 'leg_near' in f.J or 'leg_far' in f.J or at(f, 'torso_hips/kick_skirt') is not None or not any(m.startswith('leg_near/') for m, _ in f.layers): return False
    b = POSE['body']; C = dict(G=Q[13], g=Q[14], d=Q[15], D=Q[16]); oy, ox = np.argwhere((np.abs(PY + 27.5 - b[1]) < .5) & (np.abs(PX + 11.5 - b[0] + 1) < .5))[0]
    def paint(g):
        for y, r in enumerate(ST8[name].strip('\n').split('\n')):
            for x, k in enumerate(r):
                if k not in '._': g.a[oy + y, ox + x] = digits(name, k) if k.isdigit() else C.get(k) or KEYS[k]
        g.keep |= g.a > 0
    put_in(f, 'torso_hips/tunic_skirt', paint); return True


def chest8(name):
    o = np.zeros((72, 64), np.uint8)
    for y, r in enumerate(CH8[name].strip('\n').split('\n'), 22):
        for x, k in enumerate(r, 26):
            if k != '.': o[y, x] = digits(name, k) if k.isdigit() else IDX[C_ALL[k]] if k in 'gG' else KEYS[k]
    return o


def lay8(g, m, R, z): g.a[m] = R[np.clip(np.round(z).astype(int), 0, len(R) - 1)][m]; g.keep |= m
def frame(m, u):
    """Along and across a skirt half: d from the belt down, x across from the lit side, q the same from 0 to 1."""
    p = v(-u[1], u[0]); p = p if p @ LT < 0 else -p; s = PX * u[0] + PY * u[1]; x = PX * p[0] + PY * p[1]; return s - s[m].min(), x - x[m].min(), (x - x[m].min()) / max(np.ptp(x[m]), 1)
def rows_of(f, n):
    """Both halves of an arm: the mask, the side that turns away and the place along the bones."""
    s, e, h = f.J[n]; M = union(f, (n + '/sleeve', n + '/bracer')); A, D = Bone(s, e), Bone(e, h); up = seg(s, e) <= seg(e, h); q, t = np.zeros((H, W)), np.zeros((H, W))
    for m, B, o in ((M & up, A, 0), (M & ~up, D, A.n)):
        if m.any(): a, b, _ = across(m, B); q[m], t[m] = a[m], b[m] + o
    return M, q, t, A.n + D.n, up
def fold(g, M, f, n, R, dark):
    """The dark crease on the inner side of a bent elbow."""
    s, e, h = f.J[n]; o = outward(s, e, h)
    if o is not None: i = e - o * 3; g.a[(np.hypot(PX - i[0], PY - i[1]) < 1.2) & M] = R[dark]


# ---- mail: a plain form that hangs, a few ring marks, a jagged hem
def rings(z, d, x):
    d, x = np.floor(d).astype(int) + 40, np.round(x).astype(int) + 80; r = d // 3; return np.where((d % 3 == 1) & ((x + r * 5) % 9 < 2) & (z >= 1), np.minimum(np.where(z == 2, 4, z + 1), 5), z)
def mail3(f):
    for n, far in limbs(f):
        M, q, t, L, up = rows_of(f, n); k = int(far)
        def paint(g):
            z = np.array([1, 1, 2, 2, 4])[np.digitize(q, (.2, .4, .66, .88))] + k; z = np.where((t < 2) & (q > .12) & (q < .45) & (not far), 0, z); z = rings(z, t, q * 9); z = np.where(t > L - 1.6, 4, z); lay8(g, M, MAL, z); fold(g, M, f, n, MAL, 5)
        bent(f, n + '/sleeve', (n + '/bracer',), paint)
    def shade(g, m, u, k):
        d, x, q = frame(m, u); z = np.array([1, 2, 3])[np.digitize(q, (.22, .86))] if not k else np.array([2, 3])[np.digitize(q, (.5,))]; z = rings(z, d, x); e = m & ~shift(m, -int(round(u[0] * 1.4)), -int(round(u[1] * 1.4))); i = np.round(x).astype(int) % 4
        lay8(g, m, MAL, np.where(e, 4, z)); g.a[e & (i == 1)] = 0; belt(g, m, d, u)
    if not standing8(f, 'mail3'): panels(f, 12.4, 3, shade, None, back='mal5', follow=hang)
    gap8(f)


# ---- padded cloth: stitched tubes, down the body and round the arm
def pad3(f):
    for n, far in limbs(f):
        M, q, t, L, up = rows_of(f, n); k = int(far)
        def paint(g):
            i = np.floor(t + .5).astype(int) % 4; z = np.array([1, 1, 2])[np.digitize(q, (.3, .8))] + k; z = np.where((i < 3) & (q < .24) & (not far) & (t > 1) & (t < 11), 0, z); z = np.where((i == 3) & (q > .1), np.minimum(z + 1, 3), z); lay8(g, M, CLO, z); c = M & (t > L - 2.4); g.a[c] = np.where(q > .6, TWO_[1 + k], TWO_[k])[c]
        bent(f, n + '/sleeve', (n + '/bracer',), paint)
    def shade(g, m, u, k):
        d, x, q = frame(m, u); i = np.round(x).astype(int) % 5; z = np.where(q > .8, 2, 1) + k; z = np.where((i == 1) & (q < .3) & (k == 0) & (d > 1) & (d < 8), 0, z); z = np.where(i == 4, 2 + k, z); e = m & ~shift(m, -int(round(u[0] * 1.4)), -int(round(u[1] * 1.4))); lay8(g, m, CLO, z); e |= m & shift(e, -int(round(u[0])), -int(round(u[1]))); g.a[e] = np.where(q > .75, TWO_[1 + k], TWO_[k])[e]; belt(g, m, d, u)
    if not standing_pad(f): panels(f, 13.4, 3, shade, None, back='q16_0', follow=hang)
    gap8(f)
def standing_pad(f):
    ST8['pad3'] = '\n'.join('.' * a + ''.join(tube_(x, w, y) for x in range(w)) for y, (a, w) in enumerate([(4, 20), (4, 20), (3, 22), (3, 22), (3, 22), (2, 24), (2, 24), (2, 24), (2, 24), (1, 26), (1, 26), (1, 26), (1, 26), (2, 24)])); return standing8(f, 'pad3')
def tube_(x, w, y):
    p = x / w * 5; i, r = int(p), (p % 1) * w / 5; first, last = 1 <= r < 2 and 2 < y < 10, r >= w / 5 - 1; far = p >= 2.5; z = 1 + far
    if y > 11: return 'nN'[int(far)] if p < 4.3 else 'Nm'[int(p > 4.6)]
    return str(z + 1 if last and i < 4 else 0 if first and i < 1 else z)


# ---- hide: a bare skin with a pelt over the shoulders
def tufts(g, m, u, low, k):
    """Fur: the light side up, locks of three pixels, a ragged edge where low is true."""
    i = np.round(PX - PY * .35).astype(int) % 3; j = np.round(PY + (np.round(PX) % 2)).astype(int) % 4; l = -(PX * .45 + PY); l = (l - l[m].min()) / max(np.ptp(l[m]), 1)
    z = np.array([2, 1, 0])[np.digitize(l, (.3, .72))] + k; z = np.where((j == 0) & (i == 0), z + 1, z); g.a[m] = FUR[np.clip(z, 0, 3)][m]; g.a[m & low & (i == 1)] = 0; g.a[m & low & (i != 1)] = FUR[min(2 + k, 3)]; g.keep |= g.a > 0
def hide3(f):
    for n, far in limbs(f):
        s, e, h = f.J[n]; K = cap(s, e, far); k = int(far)
        def pelt(g):
            m = blob([K(-4.6, -2.4), K(-4.8, 1.6), K(-2.4, 5), K(3.4, 6), K(5.2, 3), K(5.6, 0), K(5.2, -3), K(3.4, -5.6), K(-2, -4.6)]); u = K(1, 0) - K(0, 0); u = u / np.hypot(*u); low = m & ~shift(m, -int(round(u[0] * 1.4)), -int(round(u[1] * 1.4))); tufts(g, m, u, low, k)
        insert(f, n + '/sleeve', n + '/cap', pelt)
    def shade(g, m, u, k):
        d, x, q = frame(m, u); L = d[m].max(); z = np.where(q > .82, 2, 1) + k; z = np.where((q < .1) & (k == 0), 0, z); z = np.where((np.abs(q - .5) < .07) & (d > 3), z + 1, z); lay8(g, m, TAN, z); belt(g, m, d, u)
        e = m & (d > L - 3.2); i = np.round(x).astype(int) % 3; g.a[e] = FUR[np.clip(1 + k + (q > .7) + (d > L - 1.4), 0, 3)][e]; g.a[e & (i == 0) & (d < L - 2.2)] = TAN[2]; g.a[e & (i == 1) & (d > L - 1.2)] = 0
    if not standing8(f, 'hide3'): panels(f, 11, 2.6, shade, None, back='tan3', follow=hang)
    gap8(f)


# ---- a breastplate over cloth, and half plate: the arms and hips in steel, the legs in cloth and leather
def lames(cloth):
    """Bands of steel three pixels deep down to the last rows, which are cloth."""
    def shade(g, m, u, k):
        d, x, q = frame(m, u); j = np.floor(d).astype(int) % 3; z = np.array([1, 2, 3])[np.digitize(q, (.24, .7))] + k; z = z + (j == 2); z = np.where((j == 0) & (q > .05) & (q < .3) & (k == 0), 0, z); s = d < d[m].max() - cloth
        g.put(m, f'q{14 + k}_0'); g.tone(m & (q > .78), f'q{15 + k}_0'); g.a[m & s] = ST[np.clip(z, 0, 5)][m & s]; belt(g, m, d, u)
    return shade
def breast3(f):
    """The hips of the full plate, the arms and legs of the plain hero, and a steel cap on each shoulder."""
    for n, far in limbs(f):
        s, e, h = f.J[n]; K = cap(s, e, far); k = int(far); u = K(1, 0) - K(0, 0); u = u / np.hypot(*u)
        def shoulder(g):
            m = blob([K(-4.6, -2), K(-4.6, 2), K(-2, 4.4), K(1.8, 5), K(3, 0), K(1.8, -5), K(-2, -4.4)]); tones(g, m, ball(K(-.8, 0), 5.2, k)); g.a[m & ~shift(m, -int(round(u[0])), -int(round(u[1])))] = ST[3 + k]
        insert(f, n + '/sleeve', n + '/cap', shoulder)
    if not standing(f, 'plate3'): panels(f, 8.4, 1.6, shade_cloth, None, back='q16_0', follow=hang)
    gap8(f)
def shade_cloth(g, m, u, k):
    d, x, q = frame(m, u); g.put(m, f'q{14 + k}_0'); g.tone(m & (q > .78), f'q{15 + k}_0'); g.tone(m & (np.abs(q - .42) < .045) & (d > 2.4), f'q{15 + k}_0'); g.tone(m & (q < .14) & (k == 0), 'q13_0'); belt(g, m, d, u)
def half3(f):
    for n, far in limbs(f): plate_arm(f, n, far)
    if not standing8(f, 'half3'): panels(f, 10.2, 2.4, lames(2.4), None, back='q16_0', follow=hang)
    gap8(f)


def gap8(f):
    gap7(f); m = np.logical_or.reduce([a > 0 for n, a in f.layers if n.startswith('arm_near')]); e = (shift(m, 1, 0) | shift(m, 0, 1)) & ~m
    for n, a in f.layers:
        if n.startswith(('torso', 'leg_', 'kick')) or n.startswith('arm_far') and not n.endswith('fist'):
            for R in (MAL, TAN, FUR): a[e & np.isin(a, R)] = R[-1]


SETS_.update(mail3=dict(paint=mail3, chest=chest8('mail3'), SL=MAIN, BR=MAIN), pad3=dict(paint=pad3, chest=chest8('pad3'), SL=MAIN, BR=MAIN), hide3=dict(paint=hide3, chest=chest8('hide3'), SL=MAIN, BR=LEATHER), breast3=dict(paint=breast3, chest=chest8('breast3'), SL=MAIN, BR=LEATHER), half3=dict(paint=half3, chest=chest8('half3'), SL=F5.SL, BR=F5.BR))
LOOKS = dict(padded='pad3', leather='leather2', hide='hide3', mail='mail3', scale='scale3', breastplate='breast3', half_plate='half3', full_plate='plate3')


# ---- the kneeling legs are one painted picture: it keeps its own light and shade in steel
_legs7 = V7.plate_legs
def plate_legs8(f):
    i = at(f, 'leg_far/k')
    if i is None: return _legs7(f)
    a = f.layers[i][1]; m = a > 0; o = a.copy()
    for r, k in (('trs', (2, 3, 4)), ('lth', (1, 2, 3, 5))):
        for j, z in enumerate(k): o[a == IDX[f'{r}{j}']] = ST[z]
    lit = m & (~shift(m, 0, 1) | ~shift(m, 1, 0)); low = m & ~shift(m, 0, -1)
    for e, d in ((lit, -1), (low, 1)): k = e & np.isin(o, ST); o[k] = ST[np.clip(np.searchsorted(ST, o[k]) + d, 0, 5)]
    f.layers[i] = (f.layers[i][0], o)
V7.plate_legs = plate_legs8


# ---- the painted pictures of the fall: each part of Aldric's page takes the material that covers it
_page = F5.page
SLEEVE_, BRACER_ = (101, 102, 103, 104), (105, 106, 107, 108)
S_OF = lambda r, *k: [SLOT6[f'{r}{j}'] for j in k]
STEEL_, MAIL_, LEATHER_, HIDE_, FUR_ = S_OF('stm', 1, 2, 3, 4), S_OF('mal', 1, 2, 4, 5), S_OF('hid', 0, 1, 2, 3), S_OF('tan', 0, 1, 2, 3), S_OF('fur', 0, 1, 2, 3)
# chest, hips, shoulder (six pixels of the sleeve), sleeve, forearm, legs in steel
LIE8 = dict(pad3=(MAIN, MAIN, MAIN, MAIN, MAIN, 0), leather2=(LEATHER_, LEATHER_, LEATHER_, MAIN, HID, 0), hide3=(HIDE_, HIDE_, FUR_, MAIN, LEATHER, 0), mail3=(MAIL_, MAIL_, MAIL_, MAIL_, MAIL_, 0), scale3=(STEEL_, STEEL_, STEEL_, MAIN, LEATHER, 0),
            breast3=(STEEL_, MAIN, STEEL_, MAIN, LEATHER, 0), half3=(STEEL_, STEEL_, STEEL_, STEEL_, STEEL_, 0), plate3=(STEEL_, MAIN, STEEL_, STEEL_, STEEL_, 1))
HIP_AT = {'go_down_5': 51, 'go_down_6': 53}


def lying(n, name):
    F5.SL, F5.BR, keep = SLEEVE_, BRACER_, (F5.SL, F5.BR)
    try: u, ov, at_, shut, vw = _page(n)
    finally: F5.SL, F5.BR = keep
    chest, hips, cap_, sleeve, fore, legs = LIE8[name]; X, Y = np.meshgrid(np.arange(W), np.arange(H)); whole = np.where(ov > 0, ov, u); hx = HIP_AT.get(n, 48); torso = (whole >= 13) & (whole <= 20); o = [u.copy(), ov.copy()]
    arm_ = np.isin(whole, SLEEVE_); x0 = X[arm_].min() if arm_.any() else 0; steel_ = np.isin(np.arange(256), S_OF('stm', 0, 1, 2, 3, 4, 5))
    def tone(m, ramp, src):
        """Steel and mail are lit from above, the rest keeps the light of the painting."""
        z = src.astype(int).copy()
        if ramp in (STEEL_, MAIL_):
            top_ = np.where(m.any(0), m.argmax(0), 0); h = np.maximum(m.sum(0), 1); q = (Y - top_[None]) / h[None]; z = np.array([0, 1, 2, 3])[np.digitize(q, (.3, .62, .86))]
        r = np.array(ramp)[np.clip(z, 0, 3)]
        for a in o: k = m & (a > 0); a[k] = r[k]
    for lo, m, ramp in ((13, torso & (X >= hx), chest), (13, torso & (X < hx), hips), (101, arm_ & (X < x0 + 6), cap_), (101, arm_ & (X >= x0 + 6), sleeve), (105, np.isin(whole, BRACER_), fore)):
        trim = m & (whole >= 17) & (whole <= 20); src = np.where(trim, 2, whole.astype(int) - lo)
        if m.any(): tone(m, ramp, src)
        if name == 'pad3':
            for a in o: k = trim & (a > 0); a[k] = whole[k]
    if legs:
        for a in o:
            k = (a >= 36) & (a <= 38); a[k] = np.array(S_OF('stm', 2, 3, 4))[a[k] - 36]; k = (a >= 32) & (a <= 35); a[k] = np.array(S_OF('stm', 1, 2, 3, 5))[a[k] - 32]
    if legs or name == 'half3':
        for a in o: k = (a >= 1) & (a <= 4) & (X > 66); a[k] = np.array(S_OF('stm', 1, 1, 2, 3))[a[k] - 1]
    marks = {'scale3': (chest, 4, 3, 'stm4'), 'mail3': (chest, 5, 2, 'mal4'), 'pad3': (chest, 4, 4, None)}.get(name)
    if marks:
        _, w, run, dark = marks; m = torso | (arm_ if name != 'scale3' else arm_ & (X < x0 + 6)) | (np.isin(whole, BRACER_) if name != 'scale3' else False)
        k = m & (X % w == w - 1) & ((Y + X // w * 2) % 4 < run) if name != 'mail3' else m & (X % 4 == 1) & ((Y + X // 4 * 3) % 7 < 2)
        for a in o: j = k & (a > 0); a[j] = SLOT6[dark] if dark else np.array([0] * 13 + [14, 15, 16, 16] + list(range(17, 256)))[a[j]]
    return o[0], o[1], at_, shut, vw


def page8(n):
    name = next((k for k, s in SETS_.items() if s['paint'] is NOW.get('paint')), None); return lying(n, name) if name in LIE8 else _page(n)
A5.page = F5.page = page8
