"""Bodies of the player's own hero without a head. python body5.py NAME, an outfit or a look of armor: cells/NAME_field.npz with stand, walk and run from five sides.
A color is a slot number. A frame is two pictures, what lies under the head and what lies over it, and the place of every head pixel."""
import json, math, sys
from places import ARMORS, CELLS, HERE, OUTFITS as NAMES, asked
sys.path.insert(0, str(HERE / 'field_rig'))
import armor_field
import heads5 as Hd
from base_heads import CX
from outfits5 import *
V, GX, GY, GW, GH = Hd.V, Hd.GX, Hd.GY, Hd.GW, Hd.GH
fake = lambda i: '01%02X00' % i
F_ = lambda *k: ' '.join(fake(i) for i in k)
KEY = asked(NAMES + ARMORS, 'jerkin'); LOOK = KEY if KEY in ARMORS else None; SLOTS = json.loads((HERE / 'armor_slots.json').read_text())['slots']
# last row and spread of the skirt. The sleeves of armor have slots of their own, armor_field.dress gives them their material
K = OUTFITS[KEY] if not LOOK else dict(zip(('hem', 'spread'), dict(padded=(44, 9.), leather=(40, 5.), hide=(42, 7.), mail=(44, 8.), scale=(43, 8.), breastplate=(40, 6.), half_plate=(41, 7.), full_plate=(40, 6.))[LOOK]), skirt=36, sl=(101, 102, 103, 104), br=(105, 106, 107, 108))
import cfg
cfg.C.update(sink=1, cut=17, hips=26, cx=CX, cloth=F_(14, 14, 15), low=dict(front=4, front34=2.5, side=2, back34=4, back=4), tuft=.6, tail=.8, hem=K['hem'],
             ramps=dict(sl=F_(*K['sl']), br=F_(*K['br']), hd=F_(*SK_), tr=F_(*TROU), bo=F_(*BOOT)), **{k: K[k] for k in ('bare', 'skirt', 'spread') if k in K})
import hero, stand, raster
from hero import np, HX, N, _p, PAL


def index(i):
    h = fake(i)
    if h not in HX:
        raster.ramp('z' + h + '_', h); raster.IDX[raster.NAMES[-1]] = len(raster.NAMES) - 1; HX[h] = len(raster.NAMES) - 1; raster.DOWNIDX.resize(len(raster.NAMES), refcheck=False); raster.DOWNIDX[HX[h]] = HX[h]; raster.LUT[HX[h]] = (*PAL[raster.NAMES[-1]], 255)
    return HX[h]


def painted(vw):
    b = np.zeros((60, 26), np.uint8)
    if LOOK:
        o = armor_field.torso(LOOK, vw, BOX[vw], MID[vw], K['hem'], SLOTS)
        for y, x in np.argwhere(o > 0): b[y, x] = index(int(o[y, x]))
        return b
    for y, r in enumerate(top(vw, KEY)):
        for x, k in enumerate(r):
            if k != '.': b[y, x] = index(SLOT[k])
    return b


def skull(vw):
    a = np.zeros((60, 26), np.uint8)
    for (y, x), c in Hd.HAIR['cropped'][vw].items(): a[y, x] = index(2)
    return a


for w in V: _p[w] = skull(w), painted(w); N[w] = 60
REC = {}; _place = hero.place
def place(f, name, a, cx, dx, dy, sx=None):
    if name == 'head/head': REC.update(cx=cx, dx=dx, dy=dy, sx=sx, n=a.shape[0])
    _place(f, name, a, cx, dx, dy, sx)
hero.place = place
OX, OY, W, H = raster.OX, raster.OY, raster.W, raster.H


def where(up=0, tuft=None):
    """Two maps of the canvas: which head pixel lies here (column with the swinging tuft, column without, row). 255 is none."""
    o = np.full((3, H, W), 255, np.uint8); r = REC
    for gy in range(GH):
        for gx in range(GW):
            y, x = gy - GY, gx - GX; Y = y - r['n'] + OY + r['dy'] - up; s = r['sx'](y)
            for k, z in ((0, s), (1, r['sx'](6) if y < 6 else s)):
                X = int(np.floor(x + .5 - r['cx'] + OX + r['dx'] + z))
                if 0 <= X < W and 0 <= Y < H: o[k, Y, X] = gx; o[2, Y, X] = gy
    return o


def slots(f, vw):
    """The two pictures as slot numbers."""
    f.flat(); at = [i for i, (n, _) in enumerate(f.layers) if n == 'head/head'][0]; out = []; layers = [(n, np.where(a > 0, raster.LUT[a][..., 1], 0).astype(np.uint8)) for n, a in f.layers]
    if LOOK: layers = armor_field.dress(LOOK, vw, layers, SLOTS)
    for part in (layers[:at], layers[at + 1:]):
        o = np.zeros((H, W), np.uint8)
        for _, a in part: o = np.where(a > 0, a, o)
        out.append(o)
    return out


def seat(vw, go):
    if vw != 'side': return go()
    hero.C['seat'] = 3.4
    try: return go()
    finally: del hero.C['seat']


def field():
    F = {}
    for vw in V:
        for up in (0, 1): f = seat(vw, lambda: stand.still(vw, 0., up)); F[f'stand_{vw}_{up}'] = (*slots(f, vw), where(up))
        for g in ('walk', 'run'):
            Q = hero.frames() if g == 'run' else walk()
            for i, q in enumerate(Q, 1): f = seat(vw, lambda: (hero.draw if g == 'run' else stroll)(vw, q)); F[f'{g}_{vw}_{i}'] = (*slots(f, vw), where())
    return F


def walk():
    F = hero.gait('walk')
    for q in F:
        S = lambda p, k=1: math.cos(math.tau * (k * q['t'] - p))
        q |= dict(tuft=.8 * S(.35, 2), hem=.7 * S(.1, 2), roll=.7 * S(.12), tail=.5 * S(.45, 2) - .4, swing=.6 * S(.2))
    return F


def stroll(vw, q):
    """hero.draw with the walk's own lean, and its own arms from behind."""
    lean, old = hero.GAIT['run']['lean'], hero.hang; hero.GAIT['run']['lean'] = hero.GAIT['walk']['lean']
    def hang(vw, sd, sg, sh, u, w):
        if vw not in hero.FOLD: return u, w
        w = hero.fold(vw, w); return u, hero.splay(sh, u, w, sg) if vw == 'back' else w
    hero.hang = hang
    try: return hero.draw(vw, q)
    finally: hero.GAIT['run']['lean'], hero.hang = lean, old


if __name__ == '__main__':
    CELLS.mkdir(parents=True, exist_ok=True); F = field(); import plug5; F = plug5.all_(F, 8, lambda k: k.split('_')[1])
    np.savez_compressed(CELLS / f'{KEY}_field.npz', **{f'{k}|{n}': a for k, t in F.items() for n, a in zip(('under', 'over', 'at'), t)}); print(KEY, len(F))
