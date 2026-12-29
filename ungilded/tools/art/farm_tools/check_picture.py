"""Palette, alpha and edge check of a finished picture."""
from held import *


def checked(m, tag):
    a = np.asarray(m); ok = {tuple(int(h[j:j + 2], 16) for j in (0, 2, 4)) for h in SHIPPED + list(CROPS.values())}; bad = {tuple(map(int, c)) for c in a[a[..., 3] > 0][:, :3]} - ok
    if bad: print(tag, 'off the palette', bad)
    if set(np.unique(a[..., 3])) - {0, 255}: print(tag, 'soft alpha')
    if a[0].any() or a[-1].any() or a[:, 0].any() or a[:, -1].any(): print(tag, 'touches the canvas edge')
    return m
