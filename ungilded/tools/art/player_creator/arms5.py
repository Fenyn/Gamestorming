"""Every fight picture of the player's own hero in each stance, without weapons: four slices back to front and a grip record.
stance 'one' (shield or open hand), 'two' (both hands on the grip), 'bow'. Motions: swing, thrust (one), heavy (two), bow.
python arms5.py OUTFIT: cells/OUTFIT_arms.pkl
Order in the game: a | off hand item | b | (weapon when behind) | head | c | weapon | d."""
from motions5 import *
import heroes, clips, hits, math
from clips import heel, swing as wave, walk_body, idle
from hits import bend, kneel
lunge = (heel(-9, 24), 24, (24, -5), 0); B = heroes.BASE_P

# ---- the ten attack pictures, on Aldric's timing: gather lift coil hold | cut HIT low | push cover settle
def frames(*rows): return [dict(r) for r in rows]
L_GA, L_LI, L_CO, L_HO = ((-13, -5), 0, (12, -5), 0), ((-13.5, -5), 0, (10, -8), 6), ((-14, -5), 0, (6, -15), 14), ((-14, -5), 0, (6, -14), 14)
L_PU, L_CV = (heel(-8, 16), 16, (20, -7), 0), ((-13.5, -5), 0, (13, -7), -8)
back = dict(tuft=-1, back=-1, hem=-1); up = dict(tuft=1, back=1, hem=2); go = dict(tuft=-1, back=-2, hem=-3, face='shout', legs=lunge)
ATT = {
 'swing': frames(
  dict(body=(-1, 2), lean=2, hn=(-9, -27), a=-98, hf=(18, -30), ho=(17, -28), legs=L_GA, ll=LEG, ao=-60, **back),
  dict(body=(-4, 0), lean=-1, hn=(-14, -44), a=-126, hf=(20, -34), ho=(17, -35), legs=L_LI, ll=LEG, ao=-62, behind=1, **back),
  dict(body=(-7, -1), lean=-4, hn=(-15, -58), a=-160, hf=(16, -40), ho=(14, -42), legs=L_CO, ll=LEG, ao=-44, behind=1, **up),
  dict(body=(-8, 0), lean=-5, hn=(-17, -57), a=-167, hf=(16, -39), ho=(13.5, -41), legs=L_HO, ll=LEG, ao=-44, behind=1, tuft=1, back=0, hem=1),
  dict(body=(5, 1), lean=4, tw=3, hn=(25, -42), a=-32, hf=(16, -30), ho=(4, -28), os=-5, farback=1, ao=60, smear=((3, -37), -158, 27), **go),
  dict(body=(10, 6), lean=9, tw=4, hn=(29, -20), a=26, hf=(18, -25), ho=(0, -27), os=-7, farback=1, ao=140, smear=((10, -31), -75, 24), **go),
  dict(body=(11, 8), lean=10, tw=4, hn=(27, -15), a=25, hf=(18, -23), ho=(0, -25), os=-7, farback=1, ao=140, **{**go, 'tuft': 1, 'back': 1, 'hem': 1}),
  dict(body=(5, 3), lean=4, tw=1, hn=(10, -20), a=30, hf=(21, -35), ho=(15, -28), legs=L_PU, ao=-40, **up),
  dict(body=(-3, -1), lean=-1, hn=(-7, -23), a=40, hf=(18, -43), ho=(14, -31), legs=L_CV, ll=LEG, ao=-60, tuft=1, back=1, hem=1),
  dict(body=(0, 1), lean=0, hn=(0, -26), a=0, hf=(19, -34), ho=(16, -28), ao=-60, tuft=-1, hem=-1)),
 'thrust': frames(
  dict(body=(-2, 2), lean=2, hn=(-4, -26), a=-10, hf=(18, -31), ho=(17, -31), legs=L_GA, ll=LEG, ao=-60, **back),
  dict(body=(-5, 0), lean=0, hn=(-11, -28), a=-6, hf=(17, -35), ho=(16, -36), legs=((-13.5, -5), 0, (10, -7), 5), ll=LEG, ao=-62, **back),
  dict(body=(-6, 0), lean=-1, hn=(-15, -28), a=-4, hf=(13, -38), ho=(13, -39), legs=((-14, -5), 0, (9, -9), 8), ll=LEG, ao=-44, tuft=1, back=1, hem=1),
  dict(body=(-7, 1), lean=-2, hn=(-16.5, -27.5), a=-4, hf=(12, -38), ho=(12, -39), legs=((-14, -5), 0, (9, -9), 8), ll=LEG, ao=-44, tuft=1, back=0, hem=1),
  dict(body=(5, 3), lean=4, tw=3, hn=(21, -34), a=0, hf=(16, -28), ho=(4, -29), os=-5, farback=1, ao=60, streak=1, **go),
  dict(body=(10, 7), lean=7, tw=4, hn=(33, -35), a=2, hf=(18, -24), ho=(-2.5, -28), os=-7, farback=1, ao=150, streak=1, **go),
  dict(body=(11, 8), lean=8, tw=4, hn=(32, -32), a=4, hf=(18, -23), ho=(-2, -26), os=-7, farback=1, ao=150, **{**go, 'tuft': 1, 'back': 1, 'hem': 1}),
  dict(body=(5, 3), lean=4, tw=1, hn=(14, -29), a=-4, hf=(20, -34), ho=(15, -29), legs=L_PU, ao=-40, **up),
  dict(body=(-2, 0), lean=0, hn=(-1, -27), a=-10, hf=(18, -38), ho=(15, -34), legs=L_CV, ll=LEG, ao=-60, tuft=1, back=1, hem=1),
  dict(body=(0, 1), lean=0, hn=(3, -27), a=-18, hf=(19, -34), ho=(16, -29), ao=-60, tuft=-1, hem=-1)),
 'heavy': frames(
  dict(body=(-1, 2), lean=2, hn=(9, -31), a=-78, ef=-1, legs=L_GA, ll=LEG, **back),
  dict(body=(-4, 0), lean=-1, hn=(-9, -46), a=-120, over=1, en=-1, ef=-1, legs=L_LI, ll=LEG, **back),
  dict(body=(-5, 0), lean=-4, hn=(-12, -51), a=-128, over=1, en=-1, ef=1, legs=((-14, -5), 0, (8, -11), 10), ll=LEG, **up),
  dict(body=(-6, 1), lean=-5, hn=(-14, -50), a=-134, over=1, en=-1, ef=1, legs=((-14, -5), 0, (8, -10), 10), ll=LEG, tuft=1, back=0, hem=1),
  dict(body=(5, 2), lean=5, tw=3, fs=-5, hn=(23, -41), a=-42, en=-1, ef=-1, smear=((4, -34), -150, 27), **go),
  dict(body=(9, 7), lean=10, tw=3, fs=-8, hn=(29.5, -21), a=-6, en=-1, ef=-1, smear=((8, -28), -80, 24), **go),
  dict(body=(10, 8), lean=11, tw=3, fs=-8, hn=(29, -17), a=6, en=-1, ef=-1, **{**go, 'tuft': 1, 'back': 1, 'hem': 1}),
  dict(body=(5, 3), lean=4, tw=1, hn=(17, -21), a=4, ef=-1, legs=L_PU, **up),
  dict(body=(-2, 0), lean=0, hn=(10, -25), a=-22, ef=-1, legs=L_CV, ll=LEG, tuft=1, back=1, hem=1),
  dict(body=(0, 1), lean=0, hn=(12, -29), a=-52, ef=-1, tuft=-1, hem=-1)),
 'bow': frames(
  dict(body=(-1, 1), lean=1, hn=(7, -32), hf=(21, -33), a=12, draw=.2, legs=((-12, -5), 0, (12, -5), 0), **back),
  dict(body=(-2, 0), lean=0, hn=(5, -40), hf=(23.5, -41), a=4, draw=.6, legs=((-12, -5), 0, (12, -5), 0), **back),
  dict(body=(-2, -1), lean=-1, hn=(1.5, -43.5), ne=(-9.5, -45.5), hf=(24, -44), a=0, draw=1, legs=((-12, -5), 0, (12, -5), 0), tuft=1),
  dict(body=(-2, -1), lean=-2, hn=(.5, -43.5), ne=(-10.4, -45.3), hf=(24, -44), a=0, draw=1.05, legs=((-12, -5), 0, (12, -5), 0)),
  dict(body=(-2, -1), lean=-2, hn=(.5, -43.5), ne=(-10.4, -45.3), hf=(24, -44), a=0, draw=1.05, face='shout', legs=((-12, -5), 0, (12, -5), 0)),
  dict(body=(-2, -1), lean=-2, hn=(-5, -43.5), ne=(-15.8, -44), hf=(24, -44), a=2, draw=0, shot=1, tuft=1, back=1, face='shout', legs=((-12, -5), 0, (12, -5), 0)),
  dict(body=(-2, 0), lean=-1, hn=(-7, -41), ne=(-16.2, -41), hf=(24, -42.5), a=6, draw=0, tuft=1, back=0, legs=((-12, -5), 0, (12, -5), 0)),
  dict(body=(-1, 0), lean=0, hn=(-8, -31), hf=(22, -36), a=10, draw=0, tuft=-1, legs=((-12, -5), 0, (12, -5), 0)),
  dict(body=(0, 0), lean=0, hn=(-2, -25), hf=(20, -29), a=14, draw=0, tuft=-1),
  dict(body=(0, 1), lean=0, hn=(7, -27), hf=(18.5, -25), a=21, draw=.1, hem=-1)),
}
# both hands apart on a long shaft: hn is the rear hand, the far hand leads
ATT['staff'] = frames(
  dict(body=(-1, 2), lean=2, hn=(-6, -24), a=-46, legs=L_GA, ll=LEG, **back),
  dict(body=(-4, 0), lean=-1, hn=(2, -30), a=-74, legs=L_LI, ll=LEG, **back),
  dict(body=(-5, -1), lean=-3, hn=(5, -38), a=-92, legs=((-14, -5), 0, (8, -11), 10), ll=LEG, **up),
  dict(body=(-6, 0), lean=-4, hn=(3, -38), a=-97, legs=((-14, -5), 0, (8, -10), 10), ll=LEG, tuft=1, back=0, hem=1),
  dict(body=(5, 1), lean=4, tw=3, hn=(15, -34), a=-36, smear=((8, -36), -100, 22), **go),
  dict(body=(10, 6), lean=9, tw=4, hn=(22, -24), a=10, smear=((20, -27), -48, 22), **go),
  dict(body=(11, 8), lean=10, tw=4, hn=(21, -20), a=15, **{**go, 'tuft': 1, 'back': 1, 'hem': 1}),
  dict(body=(5, 3), lean=4, tw=1, hn=(8, -23), a=2, legs=L_PU, **up),
  dict(body=(-2, 0), lean=0, hn=(-4, -23), a=-18, legs=L_CV, ll=LEG, tuft=1, back=1, hem=1),
  dict(body=(0, 1), lean=0, hn=(-7, -24), a=-30, tuft=-1, hem=-1))
ATT['drive'] = frames(
  dict(body=(-2, 2), lean=2, hn=(-11, -25), a=-18, gap=-19, legs=L_GA, ll=LEG, **back),
  dict(body=(-5, 0), lean=0, hn=(-18, -28), a=-10, gap=-23, legs=((-13.5, -5), 0, (10, -7), 5), ll=LEG, **back),
  dict(body=(-6, 0), lean=-1, hn=(-23, -30), a=-5, gap=-27, legs=((-14, -5), 0, (9, -9), 8), ll=LEG, tuft=1, back=1, hem=1),
  dict(body=(-7, 1), lean=-2, hn=(-24.5, -29.5), a=-5, gap=-27, legs=((-14, -5), 0, (9, -9), 8), ll=LEG, tuft=1, back=0, hem=1),
  dict(body=(5, 3), lean=4, tw=3, hn=(9, -33), a=-1, gap=-21, streak=1, **go),
  dict(body=(10, 7), lean=7, tw=4, hn=(27, -32), a=1, gap=-15, streak=1, **go),
  dict(body=(11, 8), lean=8, tw=4, hn=(26, -30), a=3, gap=-15, **{**go, 'tuft': 1, 'back': 1, 'hem': 1}),
  dict(body=(5, 3), lean=4, tw=1, hn=(7, -27), a=-8, gap=-17, legs=L_PU, **up),
  dict(body=(-2, 0), lean=0, hn=(-7, -25), a=-22, legs=L_CV, ll=LEG, tuft=1, back=1, hem=1),
  dict(body=(0, 1), lean=0, hn=(-7, -24), a=-30, tuft=-1, hem=-1))
import blows5
ATT |= blows5.ATT
# a spell: the hand goes up behind its light, waits, and throws it open on picture 6. c is the casting hand
C_ST = (heel(-10, 10), 10, (17, -6), 0)
CAST = frames(
  dict(body=(-1, 2), lean=2, c=(15, -26), legs=L_GA, ll=LEG, **back),
  dict(body=(-3, 0), lean=-1, c=(14, -38), legs=L_LI, ll=LEG, **back),
  dict(body=(-4, -1), lean=-3, c=(15, -48), legs=L_LI, ll=LEG, open=1, **up),
  dict(body=(-5, 0), lean=-4, c=(14, -49), legs=L_LI, ll=LEG, open=1, tuft=1, back=0, hem=1),
  dict(body=(3, 1), lean=3, tw=1, c=(27, -46), open=1, legs=C_ST, tuft=-1, back=-2, hem=-2, face='shout'),
  dict(body=(6, 3), lean=5, tw=2, c=(38, -40), open=1, legs=C_ST, tuft=-1, back=-2, hem=-3, face='shout'),
  dict(body=(6, 4), lean=5, tw=2, c=(37, -39), open=1, legs=C_ST, tuft=1, back=1, hem=1, face='shout'),
  dict(body=(2, 2), lean=2, c=(23, -33), legs=L_PU, **up),
  dict(body=(0, 1), lean=0, c=(18, -28), tuft=-1, hem=-1))
CAST_CS = (6, 7, 9, 8, 6, 14, 14, 10, 9)
# the hand that casts, and the weapon that waits: one (free hand), shield (the weapon hand), two, pole, bow (the string hand)
WAIT = {'one': [(3, -26, -30), (0, -26, -26), (-3, -26, -22), (-4, -26, -22), (-3, -23, 6), (-3, -21, 16), (-3, -21, 18), (0, -24, -10), (3, -27, -34)],
        'two': [(2, -29, -100), (-1, -29, -107), (-3, -28, -112), (-4, -28, -112), (0, -26, -108), (2, -24, -106), (2, -24, -106), (4, -27, -102), (13, -30, -68)],
        'pole': [(-4, -23, -48), (-4, -22, -76), (-6, -22, -96), (-7, -22, -98), (-1, -20, -96), (0, -19, -98), (0, -19, -98), (-3, -21, -84), (-6, -24, -46)],
        'bow': [(17, -24, 16), (16, -24, 12), (15, -25, 10), (14, -25, 10), (18, -23, 14), (20, -21, 18), (20, -21, 18), (19, -23, 18), (18.5, -25, 21)]}
WAIT |= blows5.WAIT
def cast(kind, off):
    o = {}
    for i, q in enumerate(CAST, 1):
        q = dict(q); c = q.pop('c'); w = WAIT[kind][i - 1]; near = kind in ('bow', 'aim') or off == 'shield'; k = (i - 1) / 8
        if near:      # the near shoulder is 15 further back
            hn = (c[0] - (11 if i > 4 else 5), c[1] + (6 if i > 2 else 1)); q |= dict(hn=hn, near_open=q.pop('open', 0) and kind in ('bow', 'aim'), tw=q.get('tw', 0) + (4 if 4 < i < 8 else 0))
            if kind in ('bow', 'aim'): q |= dict(hf=w[:2], a=w[2], draw=0)
            else: q |= dict(hf=(18, -30) if i < 5 else (15, -27), a=(-50, -70, -86, -90, -56, -34, -32, -36, -41)[i - 1])
            o[f'cast_{i}'] = draw(kind, q, off)
        else:
            q |= dict(ho=c, hn=w[:2], a=w[2], far_open=q.pop('open', 0), ao=(-60, -66, -80, -84, -50, -30, -28, -40, -60)[i - 1])
            if kind in TWO and i < 9 and (kind == 'two' or i > 2): q['behind'] = 1
            o[f'cast_{i}'] = draw('one', q, 'open')
        S, r = o[f'cast_{i}']; r['cast'] = r['hn'] if near else r['hf']
    return o


REST = {'pole': dict(body=(0, 1), lean=1, hn=(-7, -24), a=-34), 'one': dict(body=(1, 0), lean=1, hn=(4, -28), a=-41, hf=(19, -32), ho=(17, -27), ao=-64), 'two': dict(body=(0, 1), lean=1, hn=(12, -31), a=-72, ef=-1), 'bow': dict(body=(0, 0), lean=0, hn=(8, -27), hf=(18, -24), a=24, draw=.1)}
REST |= blows5.REST
GAP = {'two': 12, 'pole': -17}; TWO = ('two', 'pole'); KIND = dict(staff='pole', drive='pole', swing='one', thrust='one', heavy='two', bow='bow', punch='guard', kick='guard', aim='aim', reload_aim='aim', snap='one', reload_snap='one', throw='one')
BASE = {'guard': 'one', 'aim': 'bow'}      # which arms and layers a stance is built with


def pull(sh, h, lens):
    """The hand as near to its place as the arm reaches."""
    d = np.asarray(h, float) - sh; n = np.hypot(*d); r = min(max(n, abs(lens[0] - lens[1]) + 3), sum(lens) - .15); return sh + d * r / max(n, 1e-6)


def shield_grip(hf, sh, fl=(8, 11)):
    """Aldric's shield hangs on whole pixels; this is the grip that rig ends up with."""
    h = ik(sh, v(*hf), *fl, 1)[1]; return pull(sh, v(round(h[0] - 9) + 14.5, round(h[1] + 28.5) - 29.5), FAR)


def fingers(f, sh, h, on, name, dark):
    """An open hand, the palm to the front: two fingers up and the thumb ahead."""
    if not on: return
    f.layer(name)
    for x0, y0, x1, y1, c in ((0, -2, .6, -4.6, 0), (-1.6, -2, -1.8, -4, 1), (1.6, -1, 3.2, -2.6, 0)): f.put(line(h + v(x0, y0), h + v(x1, y1)), f'skn{c + dark}')


def run_legs(f, h, p, b):
    for (x, y, turn), hip, far in ((p['run'][2], 3.5, True), (p['run'][1], -1, False)): heroes.leg(f, v(hip + b[0], -23 + b[1]), v(hip + b[0] + x, y), turn, far)
    f.img('torso_hips/trousers_seat', heroes.L(h, 'torso_hips__trousers_seat'), *b)


def standing_leg(f, p, b):
    """The leg that carries a kick. The hips turn into the kick, so its hip lies nearer the middle than in heroes.legs."""
    _, _, ff, af = p['legs']; heroes.leg(f, v(p['kick'].get('far', 5.5) + b[0], -23 + b[1]), v(*ff), af, True, lens=p['ll'])
    f.img('torso_hips/trousers_seat', heroes.L('player', 'torso_hips__trousers_seat'), *b)


def stiff_boot(f, ank, ang):
    """The boot of heroes.boot off the ground, turned whole: the toes don't stay flat."""
    o = ank - rot(v(*heroes.ANKLE), ang); P = lambda q: o + rot(np.array(q, float), ang); g = lambda *q: poly([P(c) for c in q])
    f.put(g((-8, -9), (-1.4, -9), (-.6, -5), (2, -3.2), (4, -1.8), (4, 0), (-7.2, 0), (-8, -3)), 'lth1')
    f.tone(g((-4.2, -9), (-1, -9), (0, -5), (-2.6, -3)), 'lth2'); f.tone(g((-9, -1), (5, -1), (5, 1), (-9, 1)), 'lth3'); f.tone(line(P((.4, -2.6)), P((2, -2.6))), 'lth0')


def kicking_leg(f, p, b, raw):
    """The near leg in front of the skirt. The front of the skirt goes up with the thigh, a long one also hangs from the knee."""
    k = p['kick']; hip = v(k['hip'] + b[0], -23 + b[1]); ank = v(*k['foot']); n0 = len(f.layers)
    whole, heroes.boot = heroes.boot, lambda f, ank, ang, far, name: stiff_boot(f.layer(name) or f, ank, ang)
    try: heroes.leg(f, hip, ank, k['turn'], False, lens=p['ll'])
    finally: heroes.boot = whole
    knee = np.asarray(ik(hip, ank, *p['ll'], -1)[0])
    f.layers[n0:] = [(n.replace('leg_near', 'kick_near'), a) for n, a in f.layers[n0:]]
    ys = np.flatnonzero(raw.any(1)); L = len(ys)
    if not L: return
    th = (knee - hip) / np.hypot(*(knee - hip)); sh = (ank - knee) / np.hypot(*(ank - knee)); T = np.hypot(*(knee - hip)); fall = sh * .45 + v(0, 1) * .8; fall = fall / np.hypot(*fall)
    o = np.zeros_like(raw); reach = L + k.get('up', 1.5)
    if L > 8:      # the cloth between the raised thigh and the standing leg
        s = min(reach, T) * .92; low = hip + th * s + v(-th[1], th[0]) * 4.6; y1 = ys[min(int(L * .8), L - 1)]; xs = np.flatnonzero(raw[y1]); c = raw[y1, xs[-2]]
        o[poly([hip + v(-3, 0), hip + th * s, low, v(PX[0, xs[-1]] - 1, hip[1] + L * .72), hip + v(-3, L * .6)])] = c
    for a, u, s0, s1 in ((hip, th, -1., min(reach, T)), (knee, fall, 0., reach - T)):
        if s1 <= s0: continue
        m = v(-u[1], u[0]); s = (PX - a[0]) * u[0] + (PY - a[1]) * u[1]; t = (PX - a[0]) * m[0] + (PY - a[1]) * m[1]; w = 6.1 - .05 * np.clip(s, 0, 20)
        e0, e1 = 0, s1 if a is knee or reach < T + 2 else s1 + 6.2; out = np.maximum(np.maximum(-s, s - min(s1, T) if a is hip and e1 > s1 else 0), 0)      # round over the hip, and over the knee when it covers it
        for y, x in np.argwhere((s >= -6.2 if a is hip else s >= 0) & (s <= e1) & (t * t + out * out <= w * w)):
            q = (np.clip(s[y, x], 0, s1) + (0 if a is hip else T)) / reach * (L - 1); r = ys[int(np.clip(round(q), 0, L - 1))]; xs = np.flatnonzero(raw[r]); z = (t[y, x] / w[y, x] + 1) / 2 if w.ndim else .5
            o[y, x] = raw[r, xs[int(round((.3 + .7 * z) * (len(xs) - 1)))]]
    f.layers.append(('torso_hips/kick_skirt', o)); f.keep |= False


def draw(kind, p, off='shield', post=None):
    crossbow = kind == 'aim'; kind = BASE.get(kind, kind)
    p = {**B, **p}; p.setdefault('ll', (heroes.THIGH, heroes.SHIN)); f = Frame(); b = p['body']; top, hem = heroes.shears(p); ln = int(round(p['lean'])); a = p['a']; walk = p.get('walk'); o = v(0, 0)
    fs = p.get('fs', 0) + (p.get('os', 0) if kind == 'one' and off != 'shield' else 0)
    if walk:
        near, far, bob = heroes.walk_shoulders('player', walk); tw, dr = p.get('tw', 0), p.get('drop', 0); near = near + v(.9 * tw, dr); far = far + v(-.7 * tw, dr); o = v(0, bob - 1.5 + dr)
    else: near = v(-7 + b[0] + ln * .8 + p.get('tw', 0), -38.5 + b[1]); far = v(8.5 + b[0] + ln * .8 + fs, -37.5 + b[1])
    if crossbow:
        p.setdefault('draw', 1); hf = pull(far, v(*p['hf']) + o, FAR)
        if 'reach' in p: p['hn'] = tuple(hf + rot(v(*p['reach']), a) - o)
        elif 'near_open' not in p and p['hn'] is B['hn']: p['hn'] = tuple(hf + rot(v(blows5.TRIGGER, 1), a) - o)
    hn = pull(near, v(*p['hn']) + o, NEAR)
    if kind in TWO:
        g = rot(v(p.get('gap', GAP[kind]), 0), a)
        for _ in range(60): hf = pull(far, hn - g, FAR); e = hf + g - hn; hn = pull(near, hn + e * .7, NEAR)
        hf = hn - g; assert np.hypot(*(hf - far)) < sum(FAR) and np.hypot(*(hn - near)) < sum(NEAR), (p, np.hypot(*(hf - far)))
    elif kind == 'one' and off == 'shield': hf = shield_grip(v(*p['hf']) + o, far, p['fl'])
    else: hf = pull(far, v(*(p['ho'] if kind == 'one' else p['hf'])) + o, FAR)
    ne = v(*p['ne']) if 'ne' in p else None; el = bones(near, hn, NEAR, p.get('en', 1), ne, 'near'); fe = bones(far, hf, FAR, p.get('ef', 1), None, 'far')
    def mark(n): f.layers.append((n, np.zeros((H, W), np.uint8)))
    def farm(fist=True):
        if kind == 'one': mark('@off')
        limb(f, far, hf, True, fe)
        if fist: heroes.fist(f, hf, 'skn', 'arm_far/fist', 1); fingers(f, far, hf, p.get('far_open'), 'arm_far/fist', 1)
    fb = p.get('farback')
    if fb: farm()
    if walk: heroes.walk_layers(f, 'player', walk, False, p.get('tw', 0), p.get('hem', 0), bob)
    else: (run_legs if 'run' in p else (lambda f, h, p, b: standing_leg(f, p, b)) if 'kick' in p else heroes.legs)(f, 'player', p, b); f.img('torso_hips/tunic_skirt', SKIRT, *b, hem)
    raw = f.layers[-1][1].copy() if 'kick' in p else None
    if kind not in TWO and not fb: farm(kind == 'one')
    if 'kick' in p: kicking_leg(f, p, b, raw)
    n0 = len(f.layers)
    if walk:
        heroes.walk_layers(f, 'player', walk, True, p.get('tw', 0), p.get('hem', 0), bob); i = [n for n, _ in f.layers].index('head/head'); tail = f.layers[i:]; del f.layers[i:]
    else: f.img('torso_front/tunic_chest', CHEST, *b, top); tail = None
    if kind in TWO and not p.get('over'): limb(f, far, hf, True, fe)
    if p.get('behind'): mark('@main')
    if walk: f.layers += tail
    else: headset(f, 'player', p)
    if kind in TWO and p.get('over'): limb(f, far, hf, True, fe)
    if not p.get('behind'): mark('@main')
    if kind != 'one': heroes.fist(f, hf, 'skn', 'arm_far/fist', 1)
    limb(f, near, hn, False, el); heroes.fist(f, hn, 'skn', 'arm_near/fist'); fingers(f, near, hn, p.get('near_open'), 'arm_near/fist', 0)
    if kind in TWO:
        m = np.logical_or.reduce([q > 0 for n, q in f.layers if n.startswith('arm_near')]); e = np.logical_or.reduce([shift(m, x, y) for x, y in ((1, 0), (0, 1), (0, -1))])
        for n, q in f.layers:
            if n.startswith('arm_far') and not n.endswith('fist'): q[e & (q > 0)] = IDX['stl3']
    f.rec['tilt'] = p.get('tilt', 0); f.rec['c'] = (2 + b[0] + p['lean'] + p['head'][0], -43 + b[1] + p['head'][1])
    if post: f = post(f)
    drape(f)
    if 'kick' in p: f.layers[:] = [(n.replace('kick_near', 'leg_near').replace('kick_skirt', 'tunic_skirt'), q) for n, q in f.layers]
    if BARE:
        for i, (n, q) in enumerate(f.layers):
            r = n.split('/')[0]
            if n.endswith('sleeve') and r in f.arms:
                s, e = f.arms[r]; g = e - s; w = ((PX - s[0]) * g[0] + (PY - s[1]) * g[1]) / max(g @ g, 1) > BARE; fr = r == 'arm_far'
                z = q.copy(); z[w & (q > 0)] = Q[3 if fr else 2]; z[w & np.isin(q, [IDX['stl2'], IDX['stl3']])] = Q[4 if fr else 3]; f.layers[i] = (n, z)
    f.flat(); S = [np.zeros((H, W), np.uint8) for _ in range(4)]; at = 1 if kind != 'one' else 0
    for n, q in f.layers:
        if n == '@off': at = 1
        elif n == 'head/head': at = 3 if p.get('behind') else 2
        elif n == '@main': at = 1 if p.get('behind') else 3
        elif q.any():
            T = table(n, f)
            for j in np.unique(q[q > 0]):
                name = raster.NAMES[j]; k = int(name[1:].split('_')[0]) if name[0] == 'q' else T(name); assert k, (n, name); S[at][q == j] = k
    for s in S: s[OY:] = 0
    return S, dict(hn=hn + v(*p.get('slip', (0, 0))), hf=hf, a=a, ao=p.get('ao', -30), at=where(f.rec), shut=f.rec['shut'], behind=bool(p.get('behind')), **{q: p[q] for q in ('smear', 'streak', 'draw', 'shot', 'bolt', 'al', 'gone') if q in p}, **({'foot': v(*p['kick']['foot'])} if 'kicks' in p else {}))


# ---- what every stance shares: standing, walking, hurt, falling
def common(kind, off):
    """name -> (pose, what happens to the legs)."""
    R = REST[kind]; o = {}; guard, aim = kind == 'guard', kind == 'aim'; kind = BASE.get(kind, kind); one = kind == 'one'; hand = 'ho' if one and off != 'shield' else 'hf'
    if aim: R = {**R, 'hn': tuple(v(*R['hf']) + rot(v(blows5.TRIGGER, 1), R['a']))}
    def near_(p, k=1.): return tuple(np.array(R['hn']) + (np.array(p) - B['hn']) * k)
    def far_(p, k=1.): return tuple(np.array(R[hand]) + (np.array(p) - B['hf']) * k) if hand in R else None
    def turn_(sw): return R['a'] + (sw - B['sw']) * (1 if one else .45 if kind == 'two' else .3 if kind == 'pole' else -.3)
    for i, (q, _) in enumerate(idle({**B, **R, 'hf': R.get(hand, (0, 0))}, 12, .15, (8,))[2], 1): o[f'rest_{i}'] = ({**q, hand: q['hf']}, None)
    for i in range(1, 13):
        q = clips.walk_p()[2][i - 1][0]; s = 1 if one and not guard else .4
        o[f'fwalk_{i}'] = ({**R, **walk_body(i), 'hn': tuple(np.array(R['hn']) + (3 * wave(i, 2) * s - (1 if one else 0), 1.5 - .8 * wave(i, 2))), 'a': R['a'] + 1 * one + 6 * wave(i, 3.5) * s,
                            **({hand: tuple(np.array(R[hand]) + (2 * wave(i, 8) * s - 1, 2 - wave(i, 8)))} if hand in R else {})}, None)
    (cx, cy), turn, (fx, fy), give = blows5.CARRY['guard' if guard else 'aim' if aim else kind]
    for i, q in enumerate(blows5.RUN):
        by = int(round(23.4 - q[0])); t = math.tau * i / 12; sw, dip = math.cos(t), math.cos(2 * t - 1.2); arm = 1.4 if guard else .8      # the near arm goes back as the near leg comes forward
        e = {**{k: x for k, x in R.items() if k not in ('legs', 'll')}, 'run': q, 'body': (1, by), 'lean': 5, 'tuft': -1 if i % 6 < 3 else 0, 'back': -1 if i % 6 < 3 else -2, 'hem': -2 if i % 6 < 3 else -1, 'tw': .8 * sw,
             'hn': (R['hn'][0] + cx + 2 + give * arm * sw, R['hn'][1] + cy + by + .7 * give * dip), 'a': R['a'] + turn + 2.5 * give * dip * (0 if guard else 1)}
        if hand in R: e[hand] = (R[hand][0] + fx + 2 - give * arm * sw, R[hand][1] + fy + by + .7 * give * dip)
        if one: e['hf'] = e.get('hf', e.get('ho')) if hand == 'hf' else e['ho']
        o[f'run_ready_{i + 1}'] = (e, None)
    def add(name, post, keep=1., **q):
        if guard: keep *= .45
        e = {k: x for k, x in R.items() if k not in ('hn', 'hf', 'ho', 'a', 'body', 'lean', 'legs', 'll')}; p = {**e, **{k: x for k, x in q.items() if k not in ('hn', 'hf', 'sw')}, 'hn': near_(q['hn'], keep), 'a': turn_(q['sw'])}
        if hand in R: p[hand] = far_(q['hf'], keep)
        if guard:      # raised fists go with the chest
            sx, sy = p['body'][0] - 1 + .8 * (p['lean'] - 1), p['body'][1]; p['hn'], p[hand] = ((x + sx, y + sy) for x, y in (p['hn'], p[hand]))
        o[name] = (p, post)
    J, C, S_ = dict(body=(-3, 0), lean=-5, tilt=-14, hn=(5, -30), sw=-34, hf=(20, -34), face='wince', tuft=1, hem=2, back=1), hits.RECOIL, hits.SOFT; g = lambda *n: lambda f: bend(f, *n)
    add('hurt_1', g(0, 0), **{**J, **dict(body=(-1, 0), lean=-4, tilt=-12, hn=(6, -30))})
    add('hurt_2', g(2, 1), **{**C, **S_})
    add('hurt_3', g(3, 2), body=(-2, 3), lean=-3, tilt=-10, hn=(4, -26), sw=26, hf=(21, -35), face='wince', back=1)
    add('hurt_4', g(3, 2, 1), body=(-1, 3), lean=3, tilt=10, hn=(2, -21), sw=10, hf=(17, -28), face='wince', **hits.DROP)
    add('hurt_5', g(1, 1), body=(0, 1), lean=2, hn=(3, -26), sw=-26, hf=(18, -31), face='blink', hem=-1)
    add('down_1', None, **J); add('down_2', None, **C, legs=(hits.N0, 0, (12, -9), -14))
    add('down_3', None, .8, body=(-5, 7), lean=-5, tilt=-16, hn=(0, -20), sw=30, hf=(16, -23), face='wince', tuft=1, hem=1, back=2, legs=(heel(-7, 28), 28, (9.5, -5), 0))
    d4 = dict(body=(-5, 10), lean=-2, tilt=6, hn=(-6, -13), a=20, slip=(6, 3), face='wince', tuft=1, hem=1, back=1)      # the weapon leaves the hand
    if one and off == 'shield': d4 |= dict(hf=(-20, -22), farback=1, fl=(10, 12), slung=1)
    else: d4 |= dict(hf=(12, -12), ho=(12, -12), loose=1)
    if kind == 'bow': d4 |= dict(draw=0, hn=(-4, -14))
    o['down_4'] = (d4, kneel); return o


def far_open(kind, p, off, post):
    """A pose whose hands have let go of a shared grip."""
    return draw('one' if p.get('loose') else kind, p, off if BASE.get(kind, kind) == 'one' else 'open', post)


# ---- the painted pages: the sword and the shield leave, they are layers of their own now
LIE = {}
def painted(shield):
    o = {}
    for n in PAGES:
        u, ov, at, shut, _ = page(n); y = np.arange(H)[:, None]; steel = np.isin(u, (39, 40, 41, 42)); gold = np.isin(u, (29, 30, 31)); sword = (steel | gold) & (y >= 95); cap = steel & (y < 90)
        LIE[n.replace('go_down', 'down')] = (np.where(cap, u, 0), np.where(sword, u, 0)); u = np.where(sword | cap, 0, u); z = np.zeros_like(u)
        o[n.replace('go_down', 'down')] = ([u, z, ov, z.copy()], dict(at=at, shut=shut, floor=1, behind=False, hn=v(0, 0), hf=v(18, -6), a=0, ao=0))
    return o


def tidy(S, r, vw):
    u = np.where(S[1] > 0, S[1], S[0]); o = np.where(S[3] > 0, S[3], S[2]); a, b = plug5.specks(u, o, r['at'], vw); gone = ((u > 0) & (a == 0)) | ((o > 0) & (b == 0))
    if gone.any():
        for s in S: s[gone] = 0
    return S


def stance(kind, off):
    o = {n: far_open(kind, p, off, post) for n, (p, post) in common(kind, off).items()}; o |= cast(kind, off); o |= painted(off == 'shield'); return o


def motion(m, off, clip='attack', kind=None): return {f'{clip}_{i}': draw(kind or KIND[m], p, off) for i, p in enumerate(ATT[m], 1)}
def armed(off): return stance('one', off) | motion('throw', off, 'throw')


SETS = {'one_shield': lambda: armed('shield'), 'one_open': lambda: armed('open'), 'guard': lambda: stance('guard', 'open') | motion('throw', 'open', 'throw'), 'aim_': lambda: stance('aim', ''),
        'punch': lambda: motion('punch', 'open') | motion('kick', 'open', 'kick'), 'aim': lambda: motion('aim', '') | motion('reload_aim', '', 'reload'), 'snap_shield': lambda: motion('snap', 'shield'), 'snap_open': lambda: motion('snap', 'open') | motion('reload_snap', 'open', 'reload'), 'two': lambda: stance('two', ''), 'bow': lambda: stance('bow', ''),
        **{f'{m}_{o}': (lambda m=m, o=o: motion(m, o)) for m in ('swing', 'thrust') for o in ('shield', 'open')}, 'heavy': lambda: motion('heavy', ''), 'pole': lambda: stance('pole', ''), 'staff': lambda: motion('staff', ''), 'drive': lambda: motion('drive', ''), 'shoot': lambda: motion('bow', '')}


def all_sets():
    o = {}
    for s, fn in SETS.items():
        for k, (S, r) in fn().items(): o[s, k] = tidy(S, r, 'front34' if k in ('down_7', 'down_8', 'downed_1', 'awake_1') else 'side'), r
    return o


if __name__ == '__main__':
    import pickle
    A = all_sets(); CELLS.mkdir(parents=True, exist_ok=True); pickle.dump(A, open(CELLS / f'{KEY}_arms.pkl', 'wb')); print(KEY, len(A))
