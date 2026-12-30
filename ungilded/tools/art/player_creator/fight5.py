"""The fight clips of the player's own hero with sword and shield: ready stance, walk, cut, hit and fall on the fight rig, with the outfit's chest, sleeves and skirt and the place of the head.
python fight5.py OUTFIT: cells/OUTFIT_fight.npz. The last falling pictures and the lying one are Aldric's painted pages (assets/sprites/heroes/player_v3), recolored part by part."""
import math, sys
from places import CELLS, HERE, HEROES, OUTFITS as NAMES_, asked
sys.path.insert(0, str(HERE / 'fight_rig'))
import numpy as np
from PIL import Image
import heads5 as Hd, outfits5
import raster, heroes, clips, hits
from raster import *
KEY = asked(NAMES_, 'jerkin'); K = outfits5.OUTFITS[KEY]; ROWS = [''.join(r) for r in outfits5.top('front34', KEY)]
GX, GY, GW, GH = Hd.GX, Hd.GY, Hd.GW, Hd.GH
SL, BR, BARE = K['sl'], K['br'], K.get('bare')
# the outfit's own pixels get raster names of their own
def reg(i):
    n = f'q{i}_0'
    if n not in raster.IDX: raster.ramp(f'q{i}_', '01%02X00' % i); raster.IDX[n] = len(raster.NAMES) - 1; raster.DOWNIDX = np.append(raster.DOWNIDX, raster.IDX[n]).astype(np.uint8); raster.LUT[raster.IDX[n]] = (1, i, 0, 255)
    return raster.IDX[n]
Q = {i: reg(i) for i in range(1, 47)}; assert len(raster.NAMES) < 256
CHEST, SKIRT, WAIST = np.zeros((72, 64), np.uint8), np.zeros((72, 64), np.uint8), 33
for y, r in enumerate(ROWS):
    for x, k in enumerate(r):
        if k != '.': (CHEST if y <= WAIST else SKIRT)[y + 5, x + 20] = Q[outfits5.SLOT[k]]
HEM = max(y for y, r in enumerate(ROWS) if r.strip('.')) + 5
SKULL = np.zeros((72, 64), np.uint8); HX_, HY_ = 25, 6
for (y, x), c in Hd.HAIR['cropped']['side'].items(): SKULL[y + HY_, x + HX_] = Q[2]
_L, EMPTY = heroes.L, np.zeros((72, 64), np.uint8)
def L(h, n):
    if h != 'player' or not n.startswith(('torso', 'head')) or n == 'torso_hips__trousers_seat': return _L(h, n)
    return {'torso_front__tunic_chest': CHEST, 'torso_hips__tunic_skirt': SKIRT}.get(n, EMPTY)
heroes.L = L


def headset(f, h, p):
    bx, by = p['body']; dx, dy = bx + int(round(p['lean'])) + p['head'][0], by + p['head'][1]
    f.img('head/head', SKULL, dx, dy); f.rec = dict(dx=dx, dy=dy, tuft=p['tuft'], back=p['back'], shut=p['face'] in ('blink', 'wince'), tilt=0)
heroes.headset = headset; _wl = heroes.walk_layers


def walk_layers(f, h, i, front, tw=0, hem=0, bob=0, ease=False):
    g = Frame(); _wl(g, h, i, front, tw, hem, bob, ease); ln = heroes.walk_table()['player_body'][i - 1][0]; dy = bob - 1; keep = lambda n: n.startswith('leg_') or 'trousers' in n
    for n, a in g.layers:
        if n.startswith('body/reviewed'): a = np.where((PY > -20) & np.isin(a, [k for k, m in enumerate(NAMES) if m[:3] in ('trs', 'lth')]), a, 0); n = 'leg_near/patch'
        elif not keep(n): continue
        f.layers.append((n, a)); f.keep |= a > 0
    if front:
        f.img('torso_front/tunic_chest', CHEST, ln, dy); headset(f, h, dict(body=(ln, dy), lean=0, head=(0, 0), tuft=0, back=0, face='on'))
    else: f.img('torso_hips/tunic_skirt', SKIRT, ln, dy, lambda y: int(round(hem * np.clip((y - 37) / 9, 0, 1))))
heroes.walk_layers = walk_layers; _arm = heroes.arm


def arm(f, sh, h, far, *a, **k):
    r = _arm(f, sh, h, far, *a, **k); f.arms = getattr(f, 'arms', {}); f.arms['arm_far' if far else 'arm_near'] = (np.asarray(sh, float), np.asarray(r[0], float)); return r
heroes.arm = arm
def pose(tilt=0, **p):
    q = {**heroes.BASE_P, **p}; f = heroes.strap_end(heroes.player(p)); f.rec['tilt'] = tilt; b = q['body']; f.rec['c'] = (2 + b[0] + q['lean'] + q['head'][0], -43 + b[1] + q['head'][1]); return f


def hull_rows(m):
    """First and last column of the convex hull of a mask, for every row."""
    ys, xs = np.nonzero(m); pts = sorted({(int(x), int(y)) for x, y in zip(xs, ys)}); o = {}
    def half(pts):
        h = []
        for p in pts:
            while len(h) > 1 and (h[-1][0] - h[-2][0]) * (p[1] - h[-2][1]) - (h[-1][1] - h[-2][1]) * (p[0] - h[-2][0]) <= 0: h.pop()
            h.append(p)
        return h
    h = half(pts)[:-1] + half(pts[::-1])[:-1]
    for a, b in zip(h, h[1:] + h[:1]):
        for i in range(max(abs(b[1] - a[1]), 1) + 1):
            t = i / max(abs(b[1] - a[1]), 1); y = round(a[1] + (b[1] - a[1]) * t); x = a[0] + (b[0] - a[0]) * t; l, r = o.get(y, (999, -999)); o[y] = min(l, x), max(r, x)
    return o


def drape(f):
    """The skirt spreads over the thighs under it, to the knees and no farther."""
    at = [i for i, (n, _) in enumerate(f.layers) if n == 'torso_hips/tunic_skirt'][0]; a = f.layers[at][1]; ys = np.flatnonzero(a.any(1))
    if not len(ys): return
    trs = np.zeros((H, W), bool)
    for n, b in f.layers:
        if n.startswith('leg_') or n.endswith('trousers_seat'): trs |= np.isin(b, [k for k, m in enumerate(NAMES) if m[:3] == 'trs'])
    R = hull_rows(trs); lo, hi = max(R), min(R); o = np.zeros_like(a)
    for i, y in enumerate(ys):
        xs = np.flatnonzero(a[y]); l, r = xs[0], xs[-1]; q = R[min(max(y, hi), lo)]; t = min((i + 1) / 4, 1.); lim = 5 + i * .8
        A, Z = int(round(l + (min(max(q[0] - .6, l - lim), l) - l) * t)), int(round(r + (max(min(q[1] + .6, r + lim), r) - r) * t))
        for X in range(A, Z + 1):
            x = int(round(l + (X - A) / max(Z - A, 1) * (r - l))); c = a[y, x]; o[y, X] = c or (0 if A + 2 < X < Z - 2 else a[y, xs[np.abs(xs - x).argmin()]])
    f.layers[at] = (f.layers[at][0], o)


def shears(cells, deg, c):
    """Three whole-pixel shears: every head pixel keeps its place among its neighbours."""
    if not deg: return cells
    t = math.radians(deg); k, s = -math.tan(t / 2), math.sin(t); o = {}
    for (x, y), v_ in cells.items():
        u, w = x - c[0], y - c[1]; u += round(k * w); w += round(s * u); u += round(k * w); o[u + c[0], w + c[1]] = v_
    return o


def where(r, hx=HX_, hy=HY_):
    o = np.full((3, H, W), 255, np.uint8); c = [int(round(q)) for q in r.get('c', (0, 0))]
    for k, tuft in ((0, r['tuft']), (1, 0)):
        cells = {}
        for gy in range(GH):
            for gx in range(GW):
                y, x = gy - GY, gx - GX; s = int(round(tuft * np.clip((5 - y) / 4, 0, 1))) + int(round(r['back'] * .5 * np.clip((y - 14) / 5, 0, 1))); cells[x + hx - 32 + r['dx'] + s, y + hy - 66 + r['dy']] = (gx, gy)
        for (x, y), (gx, gy) in shears(cells, r['tilt'], c).items():
            X, Y = x + OX, y + OY
            if 0 <= X < W and 0 <= Y < min(H, OY): o[k, Y, X] = gx; o[2, Y, X] = gy if k == 0 or o[2, Y, X] == 255 else o[2, Y, X]
    return o


FAM = {**{f'stl{i}': 39 + i for i in range(4)}, **{f'gld{i}': 29 + min(i, 2) for i in range(3)}, **{f'lth{i}': 25 + i for i in range(4)}, **{f'trs{i}': 36 + i for i in range(3)}, 'fx0': 43, 'fx1': 44, 'ink0': 45, 'skn0': 1, 'skn1': 2, 'skn2': 3, 'skn3': 4, 'skf0': 1, 'skf1': 3, 'skf2': 4, 'brn0': 39, 'brn1': 40, 'brn2': 41, 'brn3': 41}
BOOT = {f'lth{i}': 32 + i for i in range(4)}


def table(name, f):
    if name.startswith('leg_'): return lambda n: BOOT.get(n) or FAM.get(n)
    if name.endswith('sleeve'): return lambda n: SL[int(n[-1])] if n[:3] == 'stl' else FAM.get(n)
    if name.endswith('bracer'): return lambda n: BR[int(n[-1])] if n[:3] == 'lth' else FAM.get(n)
    return FAM.get


def slots(f):
    drape(f)
    if BARE:      # a rolled sleeve: the arm below it is skin
        for i, (n, a) in enumerate(f.layers):
            p = n.split('/')[0]
            if n.endswith('sleeve') and p in getattr(f, 'arms', {}):
                s, e = f.arms[p]; d = e - s; m = ((PX - s[0]) * d[0] + (PY - s[1]) * d[1]) / max(d @ d, 1) > BARE; far = p == 'arm_far'
                b = a.copy(); b[m & (a > 0)] = Q[3 if far else 2]; dark = np.isin(a, [IDX['stl2'], IDX['stl3']]); b[m & dark] = Q[4 if far else 3]; f.layers[i] = (n, b)
    f.flat(); at = [i for i, (n, _) in enumerate(f.layers) if n == 'head/head'][0]; out = []
    for part in (f.layers[:at], f.layers[at + 1:]):
        o = np.zeros((H, W), np.uint8)
        for n, a in part:
            T = table(n, f)
            for i in np.unique(a[a > 0]):
                m = raster.NAMES[i]; k = int(m[1:].split('_')[0]) if m[0] == 'q' else T(m); assert k, (n, m); o[a == i] = k
        o[OY:] = 0; out.append(o)      # nothing hangs under the ground
    return (*out, where(f.rec), f.rec['shut'])


# ---- the painted pages: which pixels are his head, and where the new head lies. (first column, last row of the head), (view, dx, dy, tilt)
PAGES = dict(go_down_5=((55, 82), 'side', 56, 66, 12), go_down_6=((60, 92), 'side', 59, 75, 24), go_down_7=((59, 92), 'front34', 55, 78, 0), downed_1=((59, 92), 'front34', 55, 77, 0))
PAGES |= dict(go_down_8=PAGES['downed_1'], awake_1=PAGES['downed_1'])


def page(n):
    im = np.array(Image.open(HEROES / f'player_v3/{n}.png').convert('RGBA')); names = [m for m in raster.PAL if m[0] != 'q']; pal = np.array([raster.PAL[m] for m in names]).astype(int)
    (hx, hy), vw, dx, dy, tilt = PAGES[n]; under, over = np.zeros((H, W), np.uint8), np.zeros((H, W), np.uint8); lying = n not in ('go_down_5', 'go_down_6'); five = n == 'go_down_5'; long = HEM > 53
    main = {0: 13, 1: 14, 2: 15}
    for y, x in np.argwhere(im[..., 3] > 0):
        rgb = im[y, x, :3].astype(int); m = names[np.abs(pal - rgb).sum(1).argmin()]; fam, i = m[:3], m[-1]; hexa = '%02X%02X%02X' % tuple(rgb); i = int(i) if i.isdigit() else 0
        if fam[0] == 'x': fam, i = ('brn', 2)
        warm = fam in ('brn', 'lth', 'skn', 'skf', 'ink', 'eyw', 'pal', 'eyg', 'eyb') or m == 'stl0' and five and y < 75
        if x >= hx and y < hy and warm and not (fam == 'lth' and y > (87 if n == 'go_down_6' else 90) and x > 62) and not (five and x >= 73): under[y, x] = 0; continue
        sword = y >= 95 and x < 74 and fam in ('stl', 'gld', 'pal', 'brn'); k = 0
        sleeve = fam == 'stl' and not sword and (x >= 53 and y >= 80 if five else x >= 57 and y >= 84 if n == 'go_down_6' else x >= 53 and y >= 83)
        if sword: k = 39 + i if fam != 'gld' else 29 + min(i, 2)
        elif fam == 'blu': k = main[min(i, 2)]
        elif fam == 'gld': k = 17 + min(i, 2) if y < 94 else 29 + min(i, 2)
        elif sleeve: k = SL[i]
        elif fam == 'stl': k = 39 + i if y < (79 if five else 87) and i < 3 else 15 if i < 3 else 16
        elif fam in ('skn', 'skf'): k = {'skn': (1, 2, 3, 4), 'skf': (1, 3, 4)}[fam][i]
        elif fam == 'lth': k = 32 + i if x < 48 else BR[i]
        elif fam == 'trs': k = (14, 15, 16)[i] if long else 36 + i
        elif fam in ('brn', 'pal'): k = 41
        else: k = 38
        (over if x >= 62 and y >= 91 and not sword else under)[y, x] = k
    rec = dict(dx=dx - OX + 32, dy=dy - OY + 66, tuft=0, back=0, shut=n != 'awake_1', tilt=tilt, c=(dx - OX + 9, dy - OY + 15)); return under, over, where(rec, 0, 0), rec['shut'], vw


if __name__ == '__main__':
    F = {}
    for clip, frames in (('rest', clips.rest()), ('fwalk', clips.walk()), ('attack', clips.attack()), ('hurt', hits.hurt(pose)), ('down', hits.down(pose))):
        for i, f in enumerate(frames, 1): F[f'{clip}_{i}'] = slots(f)
    for n in PAGES: F[n.replace('go_down', 'down')] = page(n)[:4]
    import plug5; F = plug5.all_(F, 4, lambda k: 'front34' if k in ('down_7', 'down_8', 'downed_1', 'awake_1') else 'side')
    CELLS.mkdir(parents=True, exist_ok=True); np.savez_compressed(CELLS / f'{KEY}_fight.npz', **{f'{k}|{n}': np.asarray(a) for k, t in F.items() for n, a in zip(('under', 'over', 'at', 'shut'), t)}); print(KEY, len(F))
