"""Aldric cut into head, chest and shield from the drawings in parts/."""
from pathlib import Path
from limbs import *
PARTS = Path(__file__).parent / 'parts'
CX = dict(front=11, front34=12.5, side=9, back34=13, back=11.5)      # column over the hips
CUT = dict(front=19, front34=18, side=19, back34=19, back=19)       # first row of the chest beside the chin
_p = {}


def parts(vw):
    if vw in _p: return _p[vw]
    a = load(f'{PARTS}/aldric_{vw}.png'); n = a.shape[0]; fam3 = lambda i: NAMES[i][:3]
    hd, bd = np.zeros_like(a), np.zeros_like(a); c = CUT[vw]
    for y in range(n):
        for x in range(a.shape[1]):
            i = a[y, x]
            if not i: continue
            if y < c or (y < c + 2 and fam3(i) in ('skn', 'skf', 'brn')): hd[y, x] = i
            elif y <= 39 and (y < 37 or fam3(i) in ('gld', 'blu', 'stl')): bd[y, x] = i
            elif y <= 41 and fam3(i) == 'stl': bd[y, x] = i
    if vw == 'front34':      # shield and sleeve pixels beside the chin belong to the chest
        for y in range(16, 18):
            for x in range(8):
                if hd[y, x] and fam3(hd[y, x]) in ('stl', 'gld'): bd[y, x], hd[y, x] = hd[y, x], 0
    if vw in ('front', 'front34'): bd[28:37, dict(front=17, front34=18)[vw]:] = 0; bd[33:36, dict(front=16, front34=18)[vw]:] = np.where(np.isin(bd[33:36, dict(front=16, front34=18)[vw]:], [IDX['gld0'], IDX['gld1'], IDX['gld2']]), 0, bd[33:36, dict(front=16, front34=18)[vw]:])      # the painted hilt; draw() draws it
    bd = biggest(bd); hd = biggest(hd); sh = np.zeros_like(bd); k = dict(front34=6, side=3, back34=13).get(vw, 0)
    for y in range(n):      # the shield moves as one piece, with cloth behind it
        for x in range(k):
            if bd[y, x] and (vw != 'back34' or fam3(bd[y, x]) in ('stl', 'brn', 'gld') or y < 37 and x < 11) and not (y > 36 and fam3(bd[y, x]) in ('gld', 'blu')):
                sh[y, x] = bd[y, x]; bd[y, x] = IDX['blu2'] if x >= dict(front34=4, side=3, back34=5)[vw] and 19 < y < 37 else 0
    if vw in ('back', 'back34'): bd, sh = strip_shield(vw, bd, sh)
    _p[vw] = hd, bd, sh; return _p[vw]


PLATE = [(5, 17)] + [(4, 18)] * 11 + [(5, 17)] * 2 + [(6, 16)] * 2 + [(7, 15)] * 2 + [(8, 14), (9, 13), (10, 12), (11, 11)]      # shield columns, rows 20 to 41, as the approved painting


def plate_back(like):
    """The shield from straight behind: the painting's size and colours, with an unbroken rim."""
    o = np.zeros_like(like)
    for j, (l, r) in enumerate(PLATE):
        o[20 + j, l:r + 1] = IDX['stl2']
    m = o > 0; pad = np.pad(m, 1); inner = pad[2:, 1:-1] & pad[:-2, 1:-1] & pad[1:-1, 2:] & pad[1:-1, :-2]; ys, xs = np.nonzero(m & ~inner)
    for y, x in zip(ys, xs): o[y, x] = IDX['stl1' if y > 30 or y == 20 else 'stl0' if x < 11 else 'brn0']
    return o


def strip_shield(vw, bd, sh):
    """Away views: the shield is a whole piece of its own, and the coat under it holds no steel."""
    steel = np.isin(np.where(sh > 0, sh, bd), [i for i, n in enumerate(NAMES) if n[:3] in ('stl', 'pal', 'eyw') or n in ('brn0',)]); plate = steel if vw == 'back' else steel & (sh > 0)
    o = np.where(plate, np.where(sh > 0, sh, bd), 0).astype(bd.dtype); b = np.where((sh > 0) & ~plate, sh, bd); b[steel & ~(sh > 0)] = IDX['blu2' if vw == 'back' else 'blu1']
    if vw == 'back': b[20, [4, 18]] = 0      # the plate's corners
    return b, plate_back(b) if vw == 'back' else biggest(o)


def biggest(a):
    """Drop detached specks."""
    lab = np.zeros(a.shape, int); k = 0; size = {}
    for y, x in np.argwhere(a > 0):
        if lab[y, x]: continue
        k += 1; st = [(y, x)]; lab[y, x] = k; m = 0
        while st:
            j, i = st.pop(); m += 1
            for dj in (-1, 0, 1):
                for di in (-1, 0, 1):
                    q, r = j + dj, i + di
                    if 0 <= q < a.shape[0] and 0 <= r < a.shape[1] and a[q, r] and not lab[q, r]: lab[q, r] = k; st.append((q, r))
        size[k] = m
    o = a.copy()
    for q, m in size.items():
        if m < 12: o[lab == q] = 0
    return o


STANDHZ = 26.      # hips over the ground when he stands


AWAY = ('back', 'back34')


ORDER = ('front', 'front34', 'side', 'back34', 'back')
def pic(f): return Image.fromarray(rgba(f.flat()), 'RGBA')
