"""Aldric's homestead look: no shield, no sword. The coat's back, which the shield hid, is painted here."""
import os, sys
import aldric as PL
from aldric import *


def coat(vw):
    """Rows 19 to 38 of the back: lit from the left, belt, strap from his right shoulder to his left hip, gold hem."""
    a = np.zeros((62, 26), np.uint8); I = lambda n: IDX[n]
    l, r = dict(back=(4, 18), back34=(4, 18))[vw]; spine = dict(back=11, back34=8)[vw]
    for y in range(19, 38):
        x0 = l + (2 if y == 19 else 1 if y == 20 or 27 <= y <= 32 else 0) - (y > 35); x1 = r - (2 if y == 19 else 1 if y == 20 or 27 <= y <= 32 else 0) + (y > 35)
        for x in range(x0, x1 + 1): a[y, x] = I('blu2' if x >= x1 - (2 if vw == 'back' else 1) or y == 33 else 'blu1')
        if 21 <= y < 30 or y > 33: a[y, spine] = I('blu2')
        if 20 < y < 26: a[y, x0 + 1:x0 + 4] = I('blu0') if y < 23 else a[y, x0 + 1:x0 + 4]
        if 30 <= y <= 32: a[y, x0:x1 + 1] = I('lth2'); a[y, x1 - 2:x1 + 1] = I('lth3')
        if y == 30: a[y, x0:x1 - 2] = I('lth1')
    for y in range(19, 30):
        x = int(round(r - 3 - (y - 19) * (r - l - 5) / 11)); a[y, x:x + 2] = I('lth2'); a[y, x + 2] = I('lth3') if a[y, x + 2] else 0
    for x in range(l - 1, r + 2):
        d = abs(x - spine); a[37, x] = I('gld0' if x < r - 2 else 'gld1'); a[38, x] = I('gld1' if x < r - 2 else 'gld2') if x % 5 != 1 or d < 2 else 0
    a[19, spine - 3:spine + 4] = I('gld1'); a[38, spine] = 0; return a


def bare(vw):
    hd, bd, sh = PL.parts(vw)
    if vw in AWAY: bd = coat(vw)
    elif vw == 'front34': bd = bd.copy(); bd[:, :4] = np.where(bd[:, :4] == IDX['blu2'], 0, bd[:, :4])
    PL._p[vw] = hd, bd, np.zeros_like(bd)


for _w in ORDER: bare(_w)


KEY = dict(zip('.STVWKJBNGHLMDitu', ('', 'stl0', 'stl1', 'stl2', 'stl3', 'skn1', 'skn2', 'blu1', 'blu2', 'gld0', 'gld1', 'lth1', 'lth2', 'lth3', 'ink0', 'trs0', 'trs2')))
KEY['P'] = 'skn0'
