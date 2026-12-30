"""Joins a body cell, a head and the colours, as the game does. join(outfit, frame, look, colours) -> RGBA picture."""
import numpy as np
from PIL import Image
import heads5 as Hd, plug5
from colours5 import table
from places import CELLS
_z, _h = {}, {}


def cell(outfit, kind='field'):
    if (outfit, kind) not in _z: z = np.load(CELLS / f'{outfit}_{kind}.npz'); _z[outfit, kind] = {k: z[k] for k in z.files}
    return _z[outfit, kind]


def head(vw, hair, face, beard, hat, shut):
    k = vw, hair, face, beard, hat, shut
    if k not in _h: _h[k] = Hd.picture(Hd.compose(*k))
    return _h[k]


FRONT = 17 + Hd.GY      # from the side, hair from this row down hangs in front of the near arm


def join(outfit, frame, look, colours, vw=None, kind='field', shut=False, bald=False):
    """look = hair, face, beard, headwear. colours = skin, hair, eyes, main, second."""
    z = cell(outfit, kind); u, o, at = (z[f'{frame}|{n}'] for n in ('under', 'over', 'at')); vw = vw or frame.split('_')[1]; h = np.pad(head(vw, *look, shut), ((0, 1), (0, 1)))
    gx, gy = np.where(at[0 if not look[3] else 1] == 255, Hd.GW, at[0 if not look[3] else 1]), np.where(at[2] == 255, Hd.GH, at[2]); hd = h[np.minimum(gy, Hd.GH), np.minimum(gx, Hd.GW)]
    a = np.where(hd > 0, hd, u); a = np.where(o > 0, o, a)
    if vw == 'side': a = np.where((hd > 0) & (gy >= FRONT) & (gy < Hd.GH) & np.isin(hd, (5, 6, 7, 8)), hd, a)
    a = plug5.fill(a); t = table(*colours); lut = np.zeros((256, 4), np.uint8)
    for i, c in enumerate(t):
        if c: lut[i] = (*(int(c[k:k + 2], 16) for k in (0, 2, 4)), 255)
    r = lut[a]; assert (r[a > 0][:, 3] == 255).all(), set(a[(a > 0) & (r[..., 3] == 0)].tolist()); return Image.fromarray(r, 'RGBA')
