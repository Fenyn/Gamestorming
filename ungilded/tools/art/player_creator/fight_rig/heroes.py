"""The fight figure: standing legs, walking legs and shield are pictures in layers/ and walk/, the arms, hands, blade and other legs are drawn for each pose.
fight5.py sets chest, skirt and headset, and wraps arm, leg and walk_layers. So call them through this module."""
import json
from places import HERE
from raster import *

UP, FORE, THIGH, SHIN = 10, 11, 11.5, 11.5
_c = {}


def L(h, n):
    if n not in _c: _c[n] = load(HERE / f'fight_rig/layers/{n}.png')
    return _c[n]


# Local pixels: x right from the ground anchor, y negative up. body = whole upper body, lean = forward
# shift at the neck in pixels, head = extra head offset.
BASE_P = dict(body=(1, 0), lean=1, head=(0, 0), hn=(4, -28), sw=-41, hf=(19, -32), nl=(8, 13.5), fl=(8, 11), hem=0, tuft=0, back=0, face='on', legs='rest')
headset = None


def fist(f, h, ramp, name, dark=0):
    k = dict(h=f'{ramp}0', k=f'{ramp}1', j=f'{ramp}2') if ramp == 'skn' else dict(h='skf0', k='skn1', j='skf1', i='skf2')
    if dark: k = dict(h='skn1', k='skn2' if ramp == 'skn' else 'skf1', j='skn3' if ramp == 'skn' else 'skf2')
    f.layer(name); f.stamp(['.hkk.', 'hkkkj', 'kkkkj', 'kjkjj', '.jjj.'], h[0] - 2.5, h[1] - 2.5, {**k, 'i': k['j']})


def arm(f, sh, h, far, side, r, cuff, lens=(UP, FORE), w=1., roll=.3):
    if far: k = max(1, np.hypot(*(np.asarray(h) - sh)) / (sum(lens) - .05)); lens = tuple(q * k for q in lens)      # a stretched far arm reaches the shield's grip
    el, h = ik(sh, h, *lens, side); n = 'arm_far' if far else 'arm_near'; t = 1 if far else 0
    f.layer(n + '/bracer'); f.limb([lerp(el, h, .3), lerp(el, h, .84)], [3.2 * w, 2.7 * w], 'lth', 1 + t, mid=.3)
    f.layer(n + '/sleeve')
    m = f.limb([sh, el, lerp(el, h, roll)], [4.5 * w, 3.9 * w, 3.4 * w], r, 1 + t, hi=None if far else .93, mid=.26)
    e = lerp(el, h, roll + .1); d = (h - el) / np.hypot(*(h - el)); p = v(-d[1], d[0])
    f.tone(line(e - p * 5, e + p * 5), f'{r}{min(2 + t, 3)}')
    if cuff: f.tone(line(lerp(sh, el, .72) - v(1.5, 2), lerp(sh, el, .72) + v(1.5, 2)), 'stl3')
    return el, h, m


def blade(f, g, ang, name, L1, w, guard, pommel):
    """Shipped sword look: pale upper plane, grey lower plane, gold hilt."""
    f.layer(name); P = lambda x, y: g + rot(v(x, y), ang); up = 1 if math.cos(math.radians(ang)) >= 0 else -1
    f.put(poly([P(3, -w), P(L1 - 4, -w), P(L1, 0), P(L1 - 4, w), P(3, w)]), 'stl0')
    f.tone(poly([P(2, .35 * up), P(L1 - 1, .35 * up), P(L1 - 3, 4 * up), P(2, 4 * up)]), 'stl1')
    if w > 1.4: f.tone(poly([P(2, 1.05 * up), P(L1 - 6, 1.05 * up), P(L1 - 6, 4 * up), P(2, 4 * up)]), 'stl2')
    f.put(line(P(-pommel + 1, 0), P(2.4, 0)), 'lth3')
    f.put(poly([P(2.2, -guard), P(4, -guard), P(4, guard), P(2.2, guard)]), 'gld1')
    f.tone(poly([P(1, -guard - 1), P(5, -guard - 1), P(5, -guard * .2), P(1, -guard * .2)]), 'gld0')
    f.put(poly([P(-pommel - 1, -1.1), P(-pommel + 1.2, -1.1), P(-pommel + 1.2, 1.1), P(-pommel - 1, 1.1)]), 'gld0')


ANKLE = (-4.5, -5)      # ankle seen from the ball of the foot, sole flat


def boot(f, ank, ang, far, name):
    """Shipped boot foot, 12 px long. ang > 0 lifts the heel: the toes stay flat and the boot bends at the ball."""
    f.layer(name); ball = ank - rot(v(*ANKLE), ang); P = lambda q: ball + rot(np.array(q, float), ang); T = lambda q: ball + np.array(q, float)
    f.put(poly(P([(-8, -9), (-1.4, -9), (-.6, -5), (1.2, -3.2), (.8, 0), (-7.2, 0), (-8, -3)])), 'lth1')
    f.put(poly(T([(-.8, -3.6), (2, -3.2), (4, -1.8), (4, 0), (-.8, 0)])), 'lth1')
    f.tone(poly(P([(-4.2, -9), (-1, -9), (0, -5), (-2.6, -3)])), 'lth2')
    f.tone(poly(P([(-9, -1), (.6, -1), (.6, 1), (-9, 1)])) | poly(T([(-.6, -1), (5, -1), (5, 1), (-.6, 1)])), 'lth3')
    f.tone(line(T((.4, -2.6)), T((2, -2.6))), 'lth0')


def leg(f, hip, ank, ang, far, side=-1, lens=(THIGH, SHIN)):
    k = max(1, np.hypot(*(ank - hip)) / (sum(lens) - .05)); knee, ank = ik(hip, ank, *(q * k for q in lens), side)      # the foot never slides
    knee, ank = np.asarray(knee), np.asarray(ank); n = 'leg_far' if far else 'leg_near'
    boot(f, ank, ang, far, n + '/boot_foot')
    f.layer(n + '/trousers'); f.limb([hip, knee, lerp(knee, ank, .4)], [5.6, 5, 4.2], 'trs', 1, mid=.34)
    a, b = lerp(knee, ank, .34), ank + v(0, -1); d = (b - a) / np.hypot(*(b - a)); p = v(-d[1], d[0]); p = p if p[0] > 0 else -p
    f.layer(n + '/boot_shin'); f.limb([a, b], [4, 3.4], 'lth', 1, mid=.3)
    q = (PX - a[0]) * p[0] + (PY - a[1]) * p[1]
    cuff = poly([a - p * 4.7 - d * 1.6, a + p * 4.6 - d * 1.6, a + p * 4.4 + d * 1.6, a - p * 4.5 + d * 1.6])
    f.put(cuff, 'lth1'); f.tone(cuff & (q > 2), 'lth2'); f.tone(line(a - p * 3 - d * 1.2, a + p * 3 - d * 1.2), 'lth0')
    f.tone(line(a - p * 1 + d * 2.4, a + p * 5 + d * 2.4), 'lth3')


def legs(f, h, p, seat):
    if p['legs'] == 'rest':
        for s in ('far', 'near'):
            for q in ('trousers_thigh', 'trousers_shin', 'boot_shin', 'boot_foot'): f.img(f'leg_{s}/{q}', L(h, f'leg_{s}__{q}'))
    else:
        fn, an, ff, af = p['legs']; bx, by = p['body']
        ln = p.get('ll', (THIGH, SHIN))
        leg(f, v(5.5 + bx, -23 + by), v(*ff), af, True, lens=ln)
        leg(f, v(-3 + bx, -23 + by), v(*fn), an, False, lens=ln)
    f.img('torso_hips/trousers_seat', L(h, 'torso_hips__trousers_seat'), *seat)


def shears(p):
    """Row shifts: the waist (row 38) stays, the neck (row 24) moves by lean; hems swing below the belt."""
    return lambda y: int(round(p['lean'] * np.clip((38 - y) / 14, 0, 1))), lambda y: int(round(p['hem'] * np.clip((y - 37) / 9, 0, 1)))


def walk_table():
    if 'walk' not in _c: _c['walk'] = json.loads((HERE / 'fight_rig/walk/index.json').read_text())
    return _c['walk']


def walk_layers(f, h, i, front, tw=0, hem=0, bob=0, ease=False):
    """The legs of walk picture i (1 to 12). front: the pixels that go over the far arm."""
    for k, n in walk_table()['player']:
        if n.startswith('reviewed') != front: continue
        fn = HERE / f'fight_rig/walk/{i}_{k}.png'
        if not fn.exists(): continue
        if fn not in _c: _c[fn] = load(fn)
        side = 'leg_far/' if '@far_leg' in n else 'leg_near/' if '@near_leg' in n else 'body/'
        f.img(side + n.split('#')[0].replace('@', '_'), _c[fn])


def walk_shoulders(h, i):
    ln, bob = walk_table()['player_body'][i - 1]; return v(-7 + ln, -40 + bob), v(9 + ln, -38 + bob), bob


def walk(p):
    f = Frame(); i = p['walk']; near, far, bob = walk_shoulders('player', i)
    p = {**BASE_P, **p}; tw, hem = p.get('tw', 0), p.get('hem', 0); drop = p.get('drop', 0)
    near = near + v(.9 * tw, drop); far = far + v(-.7 * tw, drop); o = v(0, bob - 1.5 + drop); p['hn'] = v(*p['hn']) + o; p['hf'] = v(*p['hf']) + o
    walk_layers(f, 'player', i, False, tw, hem, bob); shield_arm(f, p, far); walk_layers(f, 'player', i, True, tw, hem, bob)
    for n, a in f.layers:
        if n.endswith('_chest'): a[(PX < -3.5) & (PY < near[1] - 3)] = 0      # cloth above the sunk near shoulder
    sword_arm(f, p, near); return f


def player(p):
    if p.get('walk'): return walk(p)
    f = Frame(); p = {**BASE_P, **p}; b = p['body']; top, hem = shears(p); ln = int(round(p['lean']))
    far = v(8.5 + b[0] + ln * .8, -37.5 + b[1]); near = v(-7 + b[0] + ln * .8 + p.get('tw', 0), -38.5 + b[1])
    if p.get('shback'): shield_arm(f, p, far)
    f.layer('torso_back/filled')      # Frame.flat puts filled pinholes on the first layer
    legs(f, 'player', p, b); f.img('torso_hips/tunic_skirt', L('player', 'torso_hips__tunic_skirt'), *b, hem)
    if not p.get('shback'): shield_arm(f, p, far)
    f.img('torso_front/tunic_chest', L('player', 'torso_front__tunic_chest'), *b, top); headset(f, 'player', p); sword_arm(f, p, near); return f


def shield_arm(f, p, sh):
    el, h = ik(sh, v(*p['hf']), *p['fl'], p.get('ef', 1)); dx, dy = int(round(h[0] - 9)), int(round(h[1] + 28.5))
    for n in ('rear', 'front'): f.img('arm_far/shield_' + n, L('player', 'arm_far__guard__off_shield_heater_' + n), dx, dy)
    g = v(dx + 14.5, dy - 29.5)       # the grip, middle of the shield's inner face
    arm(f, sh, g, True, p.get('ef', 1), 'stl', False, p['fl'], .92); fist(f, g, 'skn', 'arm_far/fist', 1)


def sword_arm(f, p, sh):
    if p.get('smear'):
        h = ik(sh, v(*p['hn']), *p['nl'], p.get('en', 1))[1]; smear(f, h + rot(v(29, 0), p['sw']), *p['smear'])
    el, h = ik(sh, v(*p['hn']), *p['nl'], p.get('en', 1))
    el, h, m = arm(f, sh, h, False, p.get('en', 1), 'stl', True, p['nl'])
    blade(f, h, p['sw'], 'arm_near/main_sword', 30, 1.55, 3.4, 5); fist(f, h, 'skn', 'arm_near/fist')


def smear(f, tip, c, a0, w, a1=None):
    """Flat crescent left by a blade: a0 is the thin tail, the blade tip is the head."""
    f.layer('smear'); n = 26; c = v(*c); d = tip - c; R = np.hypot(*d); a1 = math.degrees(math.atan2(d[1], d[0])) if a1 is None else a1
    s = np.linspace(.14, 1, n); A = a0 + (a1 - a0) * s
    arc = lambda k: np.array([c + rot(v(R - w * k * q ** 2.2, 0), a) for a, q in zip(A, s)])
    out = arc(0); f.put(poly(np.vstack([out, arc(1)[::-1]])), 'fx1'); f.tone(poly(np.vstack([out, arc(.4)[::-1]])), 'fx0')


def strap_end(f):
    """The shield strap's loose end, which the resting arm hides."""
    x0 = min((np.nonzero(a)[1].min() for n, a in f.layers if n == 'arm_far/fist'), default=0)
    for n, a in f.layers:
        if 'shield' in n: a[np.isin(a, [IDX[f'lth{i}'] for i in range(4)]) & (np.arange(W)[None, :] < x0 + 1)] = 0
    return f
