"""Tools for the room props whose surface is cut from the flat sprite they replace.

The sprites are bought art, so the atlas they fill is written to assets/models/room_cuts, which git hides. The builders of
draw_rooms.py work here too: their painted patches are turned into colours and share the atlas.
"""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

import draw_rooms as R
from draw_rooms import STILL, turn  # noqa: F401

HERE = Path(__file__).parent
SPRITES = HERE.parents[2] / "assets/sprites/decor"
OUT = HERE.parents[2] / "assets/models/room_cuts/src"
R.SIZE = 1536
atlas = np.zeros((R.SIZE, R.SIZE, 4), np.uint8)
tones = {}          # ramp row -> colours that stand in for it while one prop is built
props = []          # (model name, sprite, height, keeps its front, theme)
_sprites = {}


def sprite(path):
    if path not in _sprites:
        a = np.array(Image.open(SPRITES / f"{path}.png").convert("RGBA"))
        if path.startswith("rooms/"):       # these sprites carry a black shadow
            a[a[..., :3].max(-1) < 14] = 0
        _sprites[path] = a
    return _sprites[path]


FAINT = 12


def bleed(a):
    """Give every clear pixel the colour of its nearest solid neighbour."""
    a = a.copy()
    solid = a[..., 3] > 127
    if not solid.any():
        return a
    while not solid.all():
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            moved, there = np.roll(a, (dy, dx), (0, 1)), np.roll(solid, (dy, dx), (0, 1))
            if dy == 1:
                there[0] = False
            if dy == -1:
                there[-1] = False
            if dx == 1:
                there[:, 0] = False
            if dx == -1:
                there[:, -1] = False
            take = there & ~solid
            a[take] = moved[take]
            solid = solid | take
    a[..., 3] = 255
    return a


class Cut:
    """A piece of a sprite used as a paint. `sag` straightens bands that hang by that many pixels in the middle. `wrap` puts
    the piece on the front half of a turned shape and its mirror image on the back. `fit` repeats it to fill a larger face.
    `holes` keeps clear pixels clear. `turned` turns it by quarter turns."""

    def __init__(self, path, x0, y0, x1, y1, sag=0.0, wrap=False, fit=False, holes=False, turned=0, gain=1.0, fade=False):
        self.path, self.box, self.sag, self.wrap, self.fit, self.holes, self.turned, self.gain, self.fade = path, (x0, y0, x1, y1), sag, wrap, fit, holes, turned, gain, fade

    def key(self, w, h):
        return (self.path, self.box, self.sag, self.wrap, self.holes, self.turned, self.gain, self.fade) + ((w, h) if self.fit else ())

    def image(self, w, h):
        x0, y0, x1, y1 = self.box
        src = sprite(self.path)
        if self.sag:
            pad = np.zeros((src.shape[0] + 80, src.shape[1], 4), np.uint8)
            pad[:src.shape[0]] = src
            half = (x1 - x0) / 2
            cols = []
            for x in range(x0, x1):
                t = (x + 0.5 - x0) / half - 1
                d = round(self.sag * math.sqrt(max(0, 1 - t * t)))
                cols.append(pad[y0 + d:y1 + d, x])
            a = np.stack(cols, 1)
        else:
            a = src[y0:y1, x0:x1]
        if self.fade:                       # a picture that thins out into the dark turns black there
            a = a.copy()
            a[..., :3] = a[..., :3] * (a[..., 3:] / 255.0)
            a[..., 3] = np.where(a[..., 3] > FAINT, 255, 0)
        a = a.copy() if self.holes else bleed(a)
        if self.turned:
            a = np.rot90(a, self.turned)
        if self.wrap:
            n = a.shape[1]
            a = np.pad(a, ((0, 0), (n // 2, n - n // 2), (0, 0)), "symmetric")
        if self.fit:
            H, W = a.shape[:2]
            a = np.pad(a, ((0, max(0, h - H)), (0, max(0, w - W)), (0, 0)), "symmetric")[:h, :w]
        if self.gain != 1:
            a = a.copy()
            a[..., :3] = np.clip(a[..., :3] * self.gain, 0, 255)
        return a


def colours(ramp, s):
    pal = np.zeros((16, 8, 3), np.uint8)
    for row, text in {**R.RAMPS, **tones}.items():
        pal[row] = [[int(c[i:i + 2], 16) for i in (0, 2, 4)] for c in text.split()]
    step = np.clip(np.rint(s), 0, 7).astype(int)
    a = np.zeros(s.shape + (4,), np.uint8)
    a[..., :3] = pal[np.broadcast_to(ramp, s.shape).astype(int), step]
    a[..., 3] = np.where(s < -4, 0, 255)
    return a


def patch(paint, w, h, seed):
    fine = getattr(paint, "dense", 1)
    w, h = max(2, round(w * fine)), max(2, round(h * fine))
    if isinstance(paint, Cut):
        key = paint.key(w, h)
    else:
        key = (getattr(paint, "__name__", "paint"), w, h, seed, tuple(sorted(tones.items())))
    if key in R.patches:
        return R.patches[key]
    if isinstance(paint, Cut):
        a = paint.image(w, h)
    else:
        a = colours(*paint(w, h, np.random.default_rng(w * 31 + h * 17 + seed * 101)))
    h, w = a.shape[:2]
    if key in R.spots:
        x, y = R.spots[key]
        atlas[y:y + h, x:x + w] = a
    else:
        x = y = 0
    R.patches[key] = (x, y, w, h)
    return R.patches[key]


R.patch = patch


def prop(path, height, turns=False, theme=""):
    """Start the model that replaces a sprite. Models keep their front unless `turns`."""
    name = "rooms_" + path.replace("/", "_")
    tones.clear()
    if all(p[0] != name for p in props):
        props.append((name, path, height, turns, theme))
    return R.Model(name)


def box(m, size, at, front, side=None, top=None, back=None, taper=(1, 1)):
    """A box standing on `at` with a paint of its own on each face."""
    side, top, back = side or front, top or side or front, back or side or front
    x, y, z = size[0] / 2, size[1], size[2] / 2
    X, Z = x * taper[0], z * taper[1]
    o = np.array(at, float)
    lo = [o + q for q in ((-x, 0, z), (x, 0, z), (x, 0, -z), (-x, 0, -z))]
    hi = [o + q for q in ((-X, y, Z), (X, y, Z), (X, y, -Z), (-X, y, -Z))]
    for i, paint in enumerate((front, side, back, side)):
        j = (i + 1) % 4
        m.quad(hi[i], hi[j], lo[j], lo[i], paint, i, R.outward(hi[i], hi[j], lo[j], o + (0, y / 2, 0)))
    m.quad(hi[3], hi[2], hi[1], hi[0], top, 5, (0, 1, 0))
    m.quad(lo[0], lo[1], lo[2], lo[3], side, 6, (0, -1, 0))


def puff(m, path, px, depth=0.8, box=None, poly=None, at=(0, 0, 0), mid=None, ground=None, step=6, sides=6, thick=None,
         back=None, along="y", smooth=True, bulge=1.0, caps=(1, 1), top=None,
         deep=None, shift=None):
    """Blow a piece of a sprite up into a round body. Each ring takes its width from the sprite's outline; `depth` is front to
    back over side to side, never more than `thick` metres. The picture covers the front half and its mirror image the back.
    `px` is metres a pixel, `mid` and `ground` the pixel column and row that stand on `at`. `back` names another piece of the
    sprite (x0, y0, x1, y1) for the back half. `along` "x" builds the rings from left to right. `caps` rounds the first and last end by that share; `top` paints the first end. `deep` gives metres front to
    middle, and `shift` metres forward, from the top (0) to the foot (1). `back` may also be a paint."""
    src = sprite(path)
    H, W = src.shape[:2]
    mask = src[..., 3] > 127
    if poly:
        im = Image.new("1", (W, H))
        ImageDraw.Draw(im).polygon(poly, fill=1)
        mask = mask & np.array(im)
        box = (max(0, min(p[0] for p in poly)), max(0, min(p[1] for p in poly)), min(W, max(p[0] for p in poly) + 1), min(H, max(p[1] for p in poly) + 1))
    x0, y0, x1, y1 = box or (0, 0, W, H)
    mid, ground = W / 2 if mid is None else mid, H if ground is None else ground
    mask = mask[y0:y1, x0:x1]
    if along == "x":
        mask = mask.T
    rows = [r for r in range(mask.shape[0]) if mask[r].any()]
    if not rows:
        return
    first, last = rows[0], rows[-1]
    n = max(1, round((last - first) / step))
    picks = sorted({round(first + (last - first) * k / n) for k in range(n + 1)})
    rings = []
    for r in picks:
        near = [q for q in range(r - 1, r + 2) if q in rows] or [min(rows, key=lambda q: abs(q - r))]
        lo = min(np.flatnonzero(mask[q])[0] for q in near)
        hi = max(np.flatnonzero(mask[q])[-1] + 1 for q in near)
        rings.append((r + (0 if r == first else 1), lo, hi, r))
    for end, share in ((0, caps[0]), (-1, caps[1])):        # a smaller ring beyond each end rounds it off
        if share and len(rings) > 1:
            r, lo, hi, _ = rings[end]
            half = (hi - lo) / 2
            out = min(2.5, half * 0.35) * share * (-1 if end == 0 else 1)
            rings.insert(0 if end == 0 else len(rings), (r + out, lo + half * 0.45, hi - half * 0.45, r))
    paint = Cut(path, x0, y0, x1, y1)
    front = patch(paint, 1, 1, 0)
    rear = front if not back else patch(back, x1 - x0, y1 - y0, 0) if callable(back) else patch(Cut(path, *back), 1, 1, 0)
    X0, Y0 = (x0, y0)
    o = np.array(at, float)

    def corner(ring, k):
        r, lo, hi, _ = ring
        t = k / (2 * sides) * math.tau
        c, half = (lo + hi) / 2, (hi - lo) / 2
        far = half * px * depth
        if thick:
            far = min(far, thick)
        level = (r - first) / max(1, last - first)
        if deep:
            far = deep(min(1, max(0, level))) * min(1, half / max(1, (ring[2] - ring[1]) / 2))
        s = math.copysign(abs(math.sin(t)) ** bulge, math.sin(t))
        a = c - half * math.cos(t)
        x, y = (X0 + a, Y0 + r) if along == "y" else (X0 + r, Y0 + a)
        return o + ((x - mid) * px, (ground - y) * px, s * far + (shift(level) if shift else 0))

    def uv(ring, k):
        _, lo, hi, r = ring
        r = min(max(r, first + min(2, (last - first) / 4)), last - min(2, (last - first) / 4))
        f = k / sides if k <= sides else 2 - k / sides
        inset = min(2.6, (hi - lo) * 0.18)      # the sprite's dark outline stays off the sides
        a = lo + inset + (hi - lo - 2 * inset) * f
        if along == "x":
            return (r / (x1 - x0), a / (y1 - y0))
        if back and k > sides:
            return (f, (r - first) / max(1, last + 1 - first))
        return (a / (x1 - x0), r / (y1 - y0))
    mids = [sum(corner(g, k) for k in range(2 * sides)) / (2 * sides) for g in rings]
    for g in range(len(rings) - 1):
        for k in range(2 * sides):
            q = [(g, k), (g, k + 1), (g + 1, k + 1), (g + 1, k)]
            p = [corner(rings[a], b) for a, b in q]
            n = [p[i] - mids[q[i][0]] for i in range(4)]
            slope = mids[g] - mids[g + 1]
            wide = (rings[g + 1][2] - rings[g + 1][1] - rings[g][2] + rings[g][1]) / 2 * px
            slope = slope / max(1e-6, np.linalg.norm(slope)) * wide / max(1e-3, np.linalg.norm(mids[g] - mids[g + 1]))
            n = [v / max(1e-6, np.linalg.norm(v)) + np.clip(slope, -1.5, 1.5) for v in n]
            if not smooth:
                n = [sum(n)] * 4
            for t in ((0, 1, 2), (0, 2, 3)):
                if min(np.linalg.norm(p[t[u]] - p[t[(u + 1) % 3]]) for u in range(3)) > 1e-5 and min(np.linalg.norm(n[u]) for u in t) > 1e-5:
                    m.tri([p[u] for u in t], [uv(rings[q[u][0]], q[u][1]) for u in t], rear if back and k >= sides else front, [n[u] for u in t])
    for g, other in ((0, 1), (len(rings) - 1, -2)):
        if len(rings) < 2:
            break
        out = mids[g] - mids[other]
        for k in range(1, 2 * sides - 1):
            p = [corner(rings[g], b) for b in (0, k, k + 1)]
            if min(np.linalg.norm(p[u] - p[(u + 1) % 3]) for u in range(3)) > 1e-5:
                paint = patch(top, 1, 1, 0) if top and g == 0 else front
                m.tri(p, [(0.5, 0.5)] * 3 if top and g == 0 else [uv(rings[g], b) for b in (0, k, k + 1)], paint, [out] * 3)


def figure(m, path, px, mid, ground, lift, parts, flip=0):
    """A statue from the front view of its sprite. Each part is (x0, y0, x1, y1), its depth, how far it stands forward, and the
    piece that covers its back. `flip` mirrors every piece in a sprite that wide."""
    turn_box = lambda b: (flip - b[2], b[1], flip - b[0], b[3]) if flip else b
    for piece, depth, dz, *back in parts:
        tall = piece[3] - piece[1]
        puff(m, path, px, depth, box=turn_box(piece), at=(0, lift, dz), mid=flip - mid if flip else mid, ground=ground,
             step=max(4, tall / 9), sides=5, back=turn_box(back[0]) if back else None)


def extrude(m, path, piece, px, thick, at=(0, 0, 0), mid=None, ground=None, fade=False):
    """Cut the outline of a sprite out of a board `thick` metres deep."""
    x0, y0, x1, y1 = piece
    mask = sprite(path)[y0:y1, x0:x1, 3] > (FAINT if fade else 127)
    h, w = mask.shape
    mid, ground = (x0 + x1) / 2 if mid is None else mid, y1 if ground is None else ground
    P = lambda x, y, z: (at[0] + (x0 + x - mid) * px, at[1] + (ground - y0 - y) * px, at[2] + z)
    z = thick / 2
    face = Cut(path, x0, y0, x1, y1, holes=True, fade=fade)
    m.quad(P(0, 0, z), P(w, 0, z), P(w, h, z), P(0, h, z), face, 0, (0, 0, 1))
    spot = patch(face, 1, 1, 0)
    for s, a, b in ((-1, 0, w),):       # the back shows the same picture from behind
        c = [P(a, 0, -z), P(b, 0, -z), P(b, h, -z), P(a, h, -z)]
        uv = [(0, 0), (1, 0), (1, 1), (0, 1)]
        for t in ((0, 1, 2), (0, 2, 3)):
            m.tri([c[u] for u in t], [uv[u] for u in t], spot, [(0, 0, -1)] * 3)
    pad = np.pad(mask, 1)

    def wall(p, q, n, u0, v0, u1, v1):
        c = [P(*p, z), P(*q, z), P(*q, -z), P(*p, -z)]
        uv = [(u0 / w, v0 / h), (u1 / w, v1 / h), (u1 / w, v1 / h), (u0 / w, v0 / h)]
        for t in ((0, 1, 2), (0, 2, 3)):
            m.tri([c[u] for u in t], [uv[u] for u in t], spot, [n] * 3)
    for x in range(w + 1):
        edge = pad[1:-1, x + 1].astype(int) - pad[1:-1, x].astype(int)
        for sign in (1, -1):
            for a, b in runs(edge == sign):
                wall((x, a), (x, b), (-sign, 0, 0), x + 0.5 * sign, a + 0.2, x + 0.5 * sign, b - 0.2)
    for y in range(h + 1):
        edge = pad[y + 1, 1:-1].astype(int) - pad[y, 1:-1].astype(int)
        for sign in (1, -1):
            for a, b in runs(edge == sign):
                wall((a, y), (b, y), (0, sign, 0), a + 0.2, y + 0.5 * sign, b - 0.2, y + 0.5 * sign)


def runs(flags):
    """The start and end of each run of True."""
    d = np.diff(np.concatenate(([0], flags.astype(int), [0])))
    return zip(np.flatnonzero(d == 1), np.flatnonzero(d == -1))


def ball(m, at, r, paint, sides=8, squash=1.0):
    base, o = m.place
    m.place = (base, o + base @ np.array(at, float))
    ring = [(math.cos(k / 5 * math.pi) * r * squash, max(0.002, math.sin(k / 5 * math.pi) * r)) for k in range(6)]
    m.lathe(ring, sides, paint, 1)
    m.place = (base, o)


def turned(m, rings, side, top=None, sides=12, sink=0.0, mouth=None, smooth=True, spin=0.0):
    """A shape made on a wheel: `side` goes round it. `top` covers it, or with `mouth` (depth) it is open and dark inside."""
    m.lathe(rings, sides, side, 1, smooth=smooth, spin=spin)
    y, r = rings[0][0], rings[0][1]
    if mouth:
        lip = r * 0.8
        m.lathe([(y, lip), (y - 0.004, r)], sides, side, 1, smooth=False)
        m.lathe([(y - 0.004, lip), (y - mouth, lip * 0.95)], sides, R.dark, 1, inward=True)
        m.disc(y - mouth, lip * 0.95, sides, R.dark, 1)
    elif top:
        m.disc(y - sink, r, sides, top, 1)


class Lid(Cut):
    """A round lid seen at a slant (middle and half sizes in pixels), stretched back to a circle. With `even` the half nearest
    the viewer is used twice, for a lid whose knob hides its far side."""

    def __init__(self, path, cx, cy, rx, ry, even=False):
        self.even = even
        super().__init__(path, cx - rx, cy - ry, cx + rx, cy + ry)

    def key(self, w, h):
        return ("lid", self.path, self.box, self.even)

    def image(self, w, h):
        x0, y0, x1, y1 = self.box
        a = bleed(sprite(self.path)[max(0, y0):y1, max(0, x0):x1])
        n = x1 - x0
        if self.even:
            low = a[a.shape[0] // 2:]
            a = np.concatenate((low[::-1], low))
        return np.array(Image.fromarray(a).resize((n, n), 0))


def finish():
    """Write the atlas and the meshes."""
    import json
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / ".gdignore").write_text("")
    Image.fromarray(atlas).save(OUT / "cuts_atlas.png")
    (OUT / "cuts_meshes.json").write_text(json.dumps({m.name: {"v": m.v, "n": m.n, "uv": m.uv} for m in R.models}), encoding="utf-8")
    (OUT / "cuts_props.json").write_text(json.dumps(props), encoding="utf-8")
    for m in R.models:
        v = np.array(m.v)
        print(f"{m.name:28} {len(v) // 3:4} tris  {np.round(v.min(0), 2)} to {np.round(v.max(0), 2)}")
