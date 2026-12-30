"""The hit and the fall: poses, bent standing legs, the kneeling legs, and the shield and sword as they leave the hands. pose(...) is the caller's own pose function."""
import math
import numpy as np
from PIL import Image
from clips import heel
from places import HEROES
from raster import H, NAMES, PAL, W

N0 = heel(-7, 0)
JOLT = dict(body=(-3, 0), lean=-5, tilt=-14, hn=(5, -30), sw=-34, hf=(20, -34), face='wince', tuft=1, hem=2, back=1)
RECOIL = dict(body=(-5, 2), lean=-6, tilt=-22, hn=(6, -34), sw=10, hf=(21, -39), face='wince', tuft=1, hem=2, back=2)
SOFT = dict(body=(-2, 2), lean=-5, tilt=-20, hn=(8, -33), sw=10, hf=(23, -38))      # a hit he survives. The fall throws him further
DROP = dict(tuft=-1, hem=-1, back=-1)


def big(a):
    """Scale2x."""
    p = np.pad(a, 1); e = p[1:-1, 1:-1]; b = p[:-2, 1:-1]; h = p[2:, 1:-1]; d = p[1:-1, :-2]; f = p[1:-1, 2:]; o = np.zeros((a.shape[0] * 2, a.shape[1] * 2), a.dtype); k = (b != h) & (d != f)
    o[::2, ::2] = np.where(k & (d == b), d, e); o[::2, 1::2] = np.where(k & (b == f), f, e); o[1::2, ::2] = np.where(k & (d == h), d, e); o[1::2, 1::2] = np.where(k & (h == f), f, e); return o


def turn(a, deg, c, d=(0, 0)):
    """A finished layer turned about c in canvas px, clockwise, then moved by d."""
    if not deg: return np.roll(a, (d[1], d[0]), (0, 1))
    s = big(big(big(a))); t = math.radians(deg); y, x = np.mgrid[0:H, 0:W]; X = x + .5 - c[0] - d[0]; Y = y + .5 - c[1] - d[1]
    u = X * math.cos(t) + Y * math.sin(t) + c[0]; w = -X * math.sin(t) + Y * math.cos(t) + c[1]; i = np.floor(u * 8).astype(int); j = np.floor(w * 8).astype(int); ok = (i >= 0) & (j >= 0) & (i < W * 8) & (j < H * 8); o = np.zeros_like(a); o[ok] = s[j[ok], i[ok]]; return o


def bend(f, d, fwd, heel=0):
    """The standing legs with the hips d px lower: soles stay, the knees give fwd px, heel lifts the back heel."""
    y = np.arange(H)[:, None]; x = np.arange(W)[None, :]; o = []
    for n, a in f.layers:
        if n.startswith('leg_'):
            sx = np.broadcast_to(x - np.rint(fwd * np.clip(1 - abs(y - 82) / 10, 0, 1)).astype(int), a.shape)
            up = heel * np.clip((41 - x) / 5, 0, 1) * np.clip((y - 86) / 4, 0, 1) if n.startswith('leg_near') else 0
            sy = np.broadcast_to(y - np.rint(d * np.clip((89 - y) / 11, 0, 1)).astype(int) + np.rint(up).astype(int), a.shape); ok = (sy < H) & (sy >= 0) & (sx >= 0); b = np.zeros_like(a); b[ok] = a[sy[ok], sx[ok]]; a = b
        o.append((n, a))
    f.layers[:] = o; return f


def kneeling_legs():
    """Trousers and boots of Aldric's kneeling picture, as one layer."""
    im = np.array(Image.open(HEROES / 'player_prologue/fall_16.png').convert('RGBA')); P = np.array([PAL[c] for c in NAMES[1:]]).astype(int)
    a = np.where(im[..., 3] > 0, ((im[:, :, None, :3].astype(int) - P) ** 2).sum(-1).argmin(-1) + 1, 0).astype(np.uint8)
    a[~np.isin(a, [i for i, n in enumerate(NAMES) if n[:3] in ('trs', 'lth')])] = 0; a[:82] = 0; a[:, :32] = 0; return a


KNEEL = kneeling_legs()


def kneel(f):
    """The kneeling legs in place of the drawn ones."""
    out, put = [], False
    for n, a in f.layers:
        if n.startswith('leg_') or n.endswith('trousers_seat'):
            if not put: out.append(('leg_far/k', KNEEL)); put = True
        else: out.append((n, a))
    f.layers[:] = out; return f


def loose(f, d, deg, at):
    """The sword as it leaves the hand."""
    f.layers[:] = [(n, turn(a, deg, at, d) if 'main_sword' in n else a) for n, a in f.layers]; return f


def slung(f, d, deg):
    """The shield flung round behind his back on its straps, tilted as it lies in the next picture."""
    c = np.zeros((H, W), np.uint8)
    for n, a in f.layers:
        if n in ('arm_far/shield_rear', 'arm_far/shield_front'): c[a > 0] = a[a > 0]
    ys, xs = np.nonzero(c); c0 = (xs.mean() + .5, ys.mean() + .5); s = turn(c, deg, c0, (int(d[0] - c0[0]), int(d[1] - c0[1])))
    f.layers[:] = [('arm_far/shield', s)] + [(n, a) for n, a in f.layers if 'shield' not in n and (n.split('/')[0] != 'arm_far' or n.endswith('sleeve'))]; return f


def hurt(pose):
    return [bend(pose(**{**JOLT, **dict(body=(-1, 0), lean=-4, tilt=-12, hn=(6, -30))}), 0, 0),
            bend(pose(**{**RECOIL, **SOFT}), 2, 1),
            bend(pose(body=(-2, 3), lean=-3, tilt=-10, hn=(4, -26), sw=26, hf=(21, -35), face='wince', tuft=0, hem=0, back=1), 3, 2),
            bend(pose(body=(-1, 3), lean=3, tilt=10, hn=(2, -21), sw=10, hf=(17, -28), face='wince', **DROP), 3, 2, 1),
            bend(pose(body=(0, 1), lean=2, tilt=0, hn=(3, -26), sw=-26, hf=(18, -31), face='blink', tuft=0, hem=-1), 1, 1)]


def down(pose):
    """The first four pictures of the fall. The rest are painted, see page() in fight5.py."""
    return [pose(**JOLT), pose(**RECOIL, legs=(N0, 0, (12, -9), -14)),
            pose(body=(-5, 7), lean=-5, tilt=-16, hn=(0, -20), sw=30, hf=(16, -23), face='wince', tuft=1, hem=1, back=2, legs=(heel(-7, 28), 28, (9.5, -5), 0)),
            slung(loose(kneel(pose(body=(-5, 10), lean=-2, tilt=6, hn=(-6, -13), sw=20, hf=(-20, -22), fl=(10, 12), shback=1, face='wince', tuft=1, hem=1, back=1)), (6, 3), 0, (50, 85)), (34, 71), 24)]
