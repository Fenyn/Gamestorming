"""Pixel rasteriser of the fight pictures. Every frame is drawn from shapes on the native grid.
Nothing rotates finished pixels, so the light and the clusters stay correct in every pose."""
import math
import numpy as np

W, H, OX, OY = 128, 104, 52, 98   # canvas, ground anchor (first row under the soles)

PAL = {}      # name -> (r,g,b)
DOWN = {}     # name -> next darker name in the same ramp
NAMES = ['_']


def ramp(prefix, *hexes):
    """Register a ramp from light to dark as prefix0, prefix1, ..."""
    names = [f'{prefix}{i}' for i in range(len(hexes))]
    for i, (n, h) in enumerate(zip(names, hexes)):
        PAL[n] = tuple(int(h[j:j + 2], 16) for j in (0, 2, 4))
        DOWN[n] = names[min(i + 1, len(names) - 1)]
        NAMES.append(n)


# The heroes' ramps, light to dark
ramp('skn', 'F3BF99', 'EAB68C', 'C78B64', 'AA8366')
ramp('skf', 'F5C69E', 'CF946F', '93513E')
ramp('blu', '526B88', '40597B', '263A50')
ramp('gld', 'E5C47C', 'CFA65C', '967749')
ramp('stl', 'DAD9CA', '9D9E9A', '727575', '454747')
ramp('pal', 'EEE5D2', 'C3D0CE', '9CADAF', '61777F')
ramp('trs', '5C564B', '45413A', '302D29')
ramp('lth', '977253', '76543C', '523B2B', '332A22')
ramp('brn', 'CFC7B6', '967E63', '7D6751', '60493A')
ramp('red', '9C342D', '852E28', '612520')
ramp('grn', 'E2E5A9', 'A9BF58', '779539', '425A26')
ramp('ink', '382D25'); ramp('eyg', '334C1A'); ramp('eyb', '344761'); ramp('eyw', 'DFBFA5')
SHIPPED = ['263A50', '302D29', '332A22', '334C1A', '344761', '382D25', '3C2E29', '40597B', '413230', '425A26', '45413A', '454747', '493A32', '523B2B', '526B88', '583932', '5C564B', '60493A', '612520', '61777F', '727575', '76543C', '779539', '7D6751', '852E28', '93513E', '967749', '967E63', '977253', '9C342D', '9CADAF', '9D9E9A', 'A85F4D', 'A9BF58', 'AA8366', 'C3D0CE', 'C78B64', 'CF946F', 'CFA65C', 'CFC7B6', 'D4A784', 'DAD9CA', 'DFBFA5', 'E2E5A9', 'E5C47C', 'E6B898', 'EAB68C', 'EEE5D2', 'F3BF99', 'F5C69E']
for _h in SHIPPED:      # the rest of the shipped palette, each on its own
    if tuple(int(_h[j:j + 2], 16) for j in (0, 2, 4)) not in PAL.values(): ramp('x' + _h + '_', _h)
ramp('fx', 'F7F3DF', '9FB4BE')      # slash smear only
BYRGB = {c: n for n, c in PAL.items()}
IDX = {n: i for i, n in enumerate(NAMES)}


# Prologue clothes: wool, linen, iron, rust. fall_16 and the painted falls are read with these too
for _n, *_h in (('tun', '6F8597', '566C80', '40536A', '2B394A'), ('lin', 'D3C4A4', 'B7A585', '8F7D62', '655643'), ('irn', '89817A', '6B655F', '3F3B39'), ('edg', 'DAD9CA', '9D9E9A'), ('rst', '9A5B3C')): ramp(_n, *_h)
IDX.update({n: i for i, n in enumerate(NAMES)})
DOWNIDX = np.array([0] + [NAMES.index(DOWN[n]) for n in NAMES[1:]], np.uint8)

YY, XX = np.mgrid[0:H, 0:W]
PX, PY = XX + .5 - OX, YY + .5 - OY        # pixel centres in local space, y up is negative
LIGHT = np.array([-.42, -.72, .55]); LIGHT /= np.linalg.norm(LIGHT)


def v(*a): return np.array(a, float)
def lerp(a, b, t): return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t


def rot(p, deg):
    a = math.radians(deg); c, s = math.cos(a), math.sin(a)
    p = np.asarray(p, float)
    return np.stack([p[..., 0] * c - p[..., 1] * s, p[..., 0] * s + p[..., 1] * c], -1)


def poly(pts):
    pts = np.asarray(pts, float); m = np.zeros((H, W), bool); j = len(pts) - 1
    for i in range(len(pts)):
        (xi, yi), (xj, yj) = pts[i], pts[j]
        if yi != yj:
            m ^= ((yi > PY) != (yj > PY)) & (PX < (xj - xi) * (PY - yi) / (yj - yi) + xi)
        j = i
    return m


def curve(pts, closed=True, n=6):
    """Catmull-Rom through the points."""
    P = [np.asarray(p, float) for p in pts]; L = len(P); out = []
    for i in range(L if closed else L - 1):
        g = (lambda k: P[k % L]) if closed else (lambda k: P[min(max(k, 0), L - 1)])
        a, b, c, d = g(i - 1), g(i), g(i + 1), g(i + 2)
        for s in range(n):
            t = s / n
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed: out.append(P[-1])
    return np.array(out)


def blob(pts): return poly(curve(pts))


def tube(path, radii):
    """Mask and light value of a round tube along a path."""
    path = np.asarray(path, float); best = np.full((H, W), 9.); val = np.zeros((H, W))
    for i in range(len(path) - 1):
        a, b = path[i], path[i + 1]; ra, rb = radii[i], radii[i + 1]
        d = b - a; L2 = max(d @ d, 1e-6)
        t = np.clip(((PX - a[0]) * d[0] + (PY - a[1]) * d[1]) / L2, 0, 1)
        r = ra + (rb - ra) * t
        nx, ny = (PX - a[0] - d[0] * t) / r, (PY - a[1] - d[1] * t) / r
        q = np.hypot(nx, ny); nz = np.sqrt(np.clip(1 - q * q, 0, 1))
        lit = nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]
        c = q < best; best = np.where(c, q, best); val = np.where(c, lit, val)
    return best <= 1, val


def line(a, b, w=0):
    """One pixel wide line."""
    m = np.zeros((H, W), bool)
    x0, y0 = int(math.floor(a[0] + OX)), int(math.floor(a[1] + OY))
    x1, y1 = int(math.floor(b[0] + OX)), int(math.floor(b[1] + OY))
    n = max(abs(x1 - x0), abs(y1 - y0), 1)
    for i in range(n + 1):
        x = int(math.floor(x0 + (x1 - x0) * i / n + .5)); y = int(math.floor(y0 + (y1 - y0) * i / n + .5))
        if 0 <= x < W and 0 <= y < H: m[y, x] = True
    return m


def shift(m, dx, dy):
    o = np.zeros_like(m); ys, xs = np.nonzero(m); ys = ys + dy; xs = xs + dx
    k = (ys >= 0) & (ys < H) & (xs >= 0) & (xs < W); o[ys[k], xs[k]] = True
    return o


class Frame:
    def __init__(self):
        self.layers = []; self.keep = np.zeros((H, W), bool)

    def layer(self, name):
        self.layers.append((name, np.zeros((H, W), np.uint8))); return self

    @property
    def a(self): return self.layers[-1][1]

    def put(self, m, col): self.a[m] = IDX[col]; self.keep &= ~m

    def tone(self, m, col, clip=None):
        """Recolour only pixels already on the current layer."""
        m = m & (self.a > 0)
        if clip is not None: m &= clip
        self.a[m] = IDX[col]

    def limb(self, path, radii, r, start=1, hi=None, mid=.42, low=-9, clip=None):
        m, val = tube(path, radii)
        if clip is not None: m &= clip
        self.a[m] = IDX[f'{r}{start}']
        self.a[m & (val < mid)] = IDX[f'{r}{start + 1}']
        if low > -9: self.a[m & (val < low)] = IDX[f'{r}{start + 2}']
        if hi is not None: self.a[m & (val > hi)] = IDX[f'{r}{start - 1}']
        self.keep &= ~m
        return m

    def cast(self, m, dx=1, dy=2):
        """Darken what lies under a shape by one ramp step, offset away from the light."""
        s = shift(m, dx, dy) & ~m
        for _, a in self.layers[:-1]: a[s] = DOWNIDX[a[s]]

    def img(self, name, arr, dx=0, dy=0, sx=None):
        """Place a shipped 64x72 layer. dx, dy move it; sx(row) shifts single rows, so clusters stay whole."""
        self.layer(name)
        for y, x in np.argwhere(arr > 0):
            X = x - 32 + OX + dx + (sx(y) if sx else 0); Y = y - 66 + OY + dy
            if 0 <= X < W and 0 <= Y < H: self.a[Y, X] = arr[y, x]; self.keep[Y, X] = True

    def stamp(self, rows, x, y, key, keep=''):
        """Draw a pixel map with its top-left at local (x, y)."""
        x0, y0 = int(round(x)) + OX, int(round(y)) + OY
        for j, r in enumerate(rows):
            for i, c in enumerate(r):
                if c in '. ': continue
                if 0 <= y0 + j < H and 0 <= x0 + i < W:
                    self.a[y0 + j, x0 + i] = IDX[key[c]]
                    self.keep[y0 + j, x0 + i] = c in keep

    def flat(self):
        o = np.zeros((H, W), np.uint8)
        for _, a in self.layers: o = np.where(a > 0, a, o)
        c = clean(o, self.keep)
        for y, x in np.argwhere(c != o):      # keep the layers equal to the cleaned frame
            top = [a for _, a in self.layers if a[y, x]] or [self.layers[0][1]]
            for a in top if c[y, x] == 0 else top[-1:]: a[y, x] = c[y, x]
        return c


def fam(i): return NAMES[i].rstrip('0123456789')


def clean(o, keep):
    """Merge single stray pixels into their own ramp and drop detached specks."""
    for _ in range(2):
        n = o.copy()
        for y in range(1, H - 1):
            for x in range(1, W - 1):
                c = o[y, x]
                if keep[y, x]: continue
                four = [o[y - 1, x], o[y + 1, x], o[y, x - 1], o[y, x + 1]]
                if c:
                    if not any(four): n[y, x] = 0; continue
                    eight = o[y - 1:y + 2, x - 1:x + 2]
                    if (eight == c).sum() > 1: continue
                    same = [k for k in four if k and fam(k) == fam(c)]
                    if same: n[y, x] = max(set(same), key=same.count)
                elif all(four): n[y, x] = max(set(four), key=four.count)
        o = n
    return o


LUT = np.zeros((256, 4), np.uint8)
for _i, _n in enumerate(NAMES[1:], 1): LUT[_i] = (*PAL[_n], 255)


def ik(a, b, l1, l2, side):
    """Two-bone joint. side +1 or -1 picks the bend."""
    a, b = np.asarray(a, float), np.asarray(b, float); d = b - a; D = np.hypot(*d)
    D = min(max(D, abs(l1 - l2) + .01), l1 + l2 - .01); u = d / max(np.hypot(*d), 1e-6)
    k = (l1 * l1 - l2 * l2 + D * D) / (2 * D); h = math.sqrt(max(l1 * l1 - k * k, 0))
    return a + u * k + side * h * v(-u[1], u[0]), a + u * D


def load(path):
    """Read a shipped layer as palette indices."""
    from PIL import Image
    im = np.array(Image.open(path).convert('RGBA')); o = np.zeros(im.shape[:2], np.uint8)
    for y, x in np.argwhere(im[..., 3] > 0): o[y, x] = IDX[BYRGB[tuple(int(c) for c in im[y, x, :3])]]
    return o
