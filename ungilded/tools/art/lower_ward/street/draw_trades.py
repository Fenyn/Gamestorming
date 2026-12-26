"""Paint the ward's third street atlas, 512 x 512, 64 pixels to a metre: the gutter, the old road's slabs, the trade signs and market goods.

    python draw_trades.py

Only the ward's palette. Writes atlas_trades.png and regions_trades.json. The shapes are in gutter.gd, signs.gd and wares.gd.
"""
import json
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).parent
R = {
    "stone": "12171a 1a2124 242c2f 30393b 3e4847", "cobble": "181b24 20242f 2a2f3b 353b48 424956", "wood": "1c1613 2b211b 3d3026 504032 645240",
    "plaster": "3f372f 51473c 63584a 756959", "copper": "30211a 453024 5c4231 704c25 916e46", "cloth": "353034 4a4447 625a59 7c7370",
    "moss": "090b04 141b0b 1f2815 2c3a20", "brick": "241917 35231f 482f29 5b3c33 6e4a3d", "iron": "1a1c21 282b31 3a3e45",
    "lamp": "e0641a ffa53a ffe08a",
    "mud": "211b14 32281d",  # the mud that ground/paint_ground.py lays on the paving
}
R = {k: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in v.split()] for k, v in R.items()}
atlas, regions, used = np.zeros((512, 512, 4), np.uint8), {}, set()


def noise(seed, w, h, cell):
    """Smooth noise from 0 to 1 that repeats at the sheet's edges, in steps of 2 pixels."""
    nx, ny = max(1, round(w / cell)), max(1, round(h / cell))
    g = np.random.default_rng(seed).random((ny, nx))
    y, x = np.arange(h) // 2 * 2 / h * ny, np.arange(w) // 2 * 2 / w * nx
    yi, xi = y.astype(int), x.astype(int)
    fy, fx = (y - yi)[:, None], (x - xi)[None]
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    a, b, c, d = (g[(yi + j) % ny][:, (xi + i) % nx] for j in (0, 1) for i in (0, 1))
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def grid(w, h):
    y, x = np.mgrid[0:h, 0:w] // 2 * 2 + 1
    return x.astype(float), y.astype(float)


def sheet(w, h): return np.zeros((h, w, 4), np.uint8)


def lay(img, mask, ramp, step, alpha=255):
    """Flat colour, not mixed with what is under it, so that every pixel stays on the palette."""
    img[mask] = (*R[ramp][step], alpha)


def put(name, img, x, y):
    h, w = img.shape[:2]
    assert not any(x < a + c and a < x + w and y < b + d and b < y + h for a, b, c, d in regions.values()), name
    atlas[y:y + h, x:x + w] = img
    regions[name] = [x, y, w, h]




def ink(img, mask, ramp, step): lay(img, mask, ramp, step)


# ---- the gutter's bed, 0.34 m wide, along x. The far wall of the channel is at the top edge. The ends join.
W, D = 128, 22
x, y = grid(W, D)
y0, x0 = np.mgrid[0:D, 0:W]


def bed(seed, silt, scraps):
    n, f, big = noise(seed, W, 128, 22)[:D], noise(seed + 1, W, 128, 7)[:D], noise(seed + 2, W, 128, 42)[:D]
    img = sheet(W, D)
    ink(img, np.ones((D, W), bool), "stone", 0)
    # The far side: courses of old stone going down into the shade, wet at the foot.
    joint = (x0 + (seed * 7)) % 37 < 1
    ink(img, y0 < 4, "stone", 1)
    ink(img, (y0 < 6) & (n > 0.7) & (f > 0.45), "moss", 1)
    ink(img, (y0 < 6) & joint, "stone", 0)
    ink(img, (y0 >= 5) & (y0 < 7), "wood", 0)
    # Silt lies along the near side and reaches into the water where it is deep.
    bank = 21.5 - y0 - 12 * silt * (0.1 + big * 1.5)
    low = y0 >= 7
    ink(img, low & (bank < 2), "mud", 0)
    ink(img, low & (bank < 0.4), "mud", 1)
    ink(img, low & (y0 < 9) & (n < 0.3), "mud", 0)
    # Dull light on the water, in broad broken lengths, a step or two over the bed.
    sky = low & (y0 > 9) & (bank > 3.5)
    ink(img, sky & (big + 0.5 * (n - 0.5) > 0.5) & (y0 < 17), "stone", 1)
    ink(img, sky & (big + 0.5 * (n - 0.5) > 0.66) & (y0 > 10) & (y0 < 15), "stone", 2)
    r = np.random.default_rng(seed)
    for _ in range(scraps):
        a, b = int(r.integers(4, W - 8)), int(r.integers(9, 18))
        ramp, s = [("moss", 3), ("plaster", 1), ("wood", 3), ("cloth", 1), ("copper", 1)][int(r.integers(5))]
        img[b:b + 2, a:a + int(r.integers(2, 5))] = (*R[ramp][s], 255)
        img[b + 2, a:a + 3] = (*R["mud"][0], 255)
    return img


for k, q in enumerate(((201, 0.1, 0), (217, 0.35, 2), (229, 0.2, 1), (243, 0.6, 5))): put("bed_" + "abcd"[k], bed(*q), k * 128, 0)

# ---- worn channel stones, darker than the paving, with mud trodden on to them
W, D = 128, 24
for k, seed in enumerate((301, 317)):
    n, f, big = noise(seed, W, 128, 18)[:D], noise(seed + 1, W, 128, 6)[:D], noise(seed + 2, W, 128, 44)[:D]
    img = sheet(W, D)
    ink(img, f >= -1, "stone", 1 if k else 2)
    ink(img, n > 0.6, "stone", 2)
    ink(img, (n > 0.72) & (f > 0.35), "stone", 3)
    ink(img, n < 0.36, "stone", 1)
    ink(img, big + 0.3 * (f - 0.5) > 0.84, "mud", 1)
    ink(img, big + 0.3 * (f - 0.5) > 0.95, "mud", 0)
    ink(img, (f < 0.16), "stone", 0)
    put("gutstone_" + "ab"[k], img, k * 128, 24)
img = sheet(128, 8)
f, n = noise(331, 128, 128, 8)[:8], noise(332, 128, 128, 26)[:8]
ink(img, f >= -1, "stone", 2)
ink(img, n > 0.52, "stone", 3)
ink(img, n < 0.2, "mud", 1)
ink(img, f < 0.2, "stone", 1)
put("gutstone_edge", img, 256, 24)
# Mud that has crept over the stones from the lane, ragged at the top edge.
img = sheet(128, 20)
x, y = grid(128, 20)
n, f = noise(341, 128, 128, 17)[:20], noise(342, 128, 128, 6)[:20]
m = y > 3 + 11 * n * (0.5 + noise(343, 128, 128, 40)[:20])
ink(img, m, "mud", 0)
ink(img, m & (np.roll(m, 3, 0)) & (f > 0.34), "mud", 1)
ink(img, m & (f > 0.8), "wood", 2)
img[(y > 12) & (f + (y - 12) / 14 > 1.02)] = 0
put("mud_lip", img, 384, 24)
# A cart rut worn into the slabs, along x: a dark groove, its far lip worn pale.
img = sheet(128, 14)
x, y = grid(128, 14)
y0 = np.mgrid[0:14, 0:128][0]
n, f = noise(351, 128, 128, 30)[:14], noise(352, 128, 128, 8)[:14]
c = 6.5 + 2.2 * (n[0:1] - 0.5)
half = 3.1 + 2.4 * (n - 0.4)
o = abs(y0 - c)
ink(img, (o < half + 1.4) & (f > 0.3), "stone", 1)
ink(img, o < half, "stone", 0)
ink(img, (o < half - 1.2) & (n > 0.5), "mud", 0)
ink(img, (o < half - 1.6) & (f > 0.6) & (n > 0.5), "mud", 1)
ink(img, (y0 > c) & (o >= half) & (o < half + 1.1) & (f > 0.5), "stone", 3)
put("rut", img, 256, 34)

# ---- the old road's slabs: hollows trodden smooth, chips, cracks
for k, seed in enumerate((401, 419, 433, 451)):
    w, h = 96, 84
    x, y = grid(w, h)
    n, f, big = noise(seed, w, h, 26), noise(seed + 1, w, h, 7), noise(seed + 2, w, h, 52)
    img = sheet(w, h)
    ink(img, f >= -1, "stone", 2)
    tread = 0.45 * big + 0.55 * n + 0.16 * (f - 0.5)
    ink(img, tread > 0.54, "stone", 3)
    ink(img, (tread > 0.76) & (f > 0.3), "stone", 4) if k == 0 else None
    ink(img, tread < 0.36, "stone", 1)
    ink(img, tread < 0.22, "mud", 0)
    ink(img, f < 0.11, "stone", 1)
    if k > 1:
        r = np.random.default_rng(seed)
        px, py = float(r.integers(20, 70)), 0.0
        while py < h:
            q = int(np.clip(px, 1, w - 3))
            img[int(py):int(py) + 2, q:q + 2] = (*R["stone"][0], 255)
            img[int(py):int(py) + 2, q + 2:q + 3] = (*R["stone"][3], 255)
            py += 2
            px += r.choice([-2, -1, 0, 1, 2]) + (1 if k == 3 else -0.6)
    put("slab_" + "abcd"[k], img, k * 97, 50)
# Cobbles that filled a hole where a slab was taken: as big as the square's, in its colours, ragged at the rim.
w, h = 96, 84
x0, y0 = np.meshgrid(np.arange(w), np.arange(h))
img = sheet(w, h)
rag = noise(471, w, h, 16)
ink(img, np.minimum(np.minimum(x0, w - x0), np.minimum(y0, h - y0)) > 1 + 7 * rag, "mud", 0)
r = np.random.default_rng(77)
for row in range(6):
    for col in range(5):
        cx, cy = col * 21 + 6 + (row % 2) * 10 + r.integers(-2, 3), row * 14.5 + 6 + r.integers(-1, 2)
        a, b = 10 + 1.4 * r.random(), 6.9 + 0.8 * r.random()
        q = np.maximum(abs(x0 - cx) / a, abs(y0 - cy) / b) + 0.4 * np.maximum(0, abs(x0 - cx) / a + abs(y0 - cy) / b - 1.25)
        if r.random() < 0.05 or cx + a > w or cy + b > h: continue
        s = int(r.integers(1, 3))
        ink(img, q < 1, "stone", s)
        ink(img, (q < 0.72) & (y0 < cy + 1), "stone", s + 1)
put("cobbles", img, 388, 50)


# ---- trade signs: a board of 46 x 46 pixels, and what is painted on it. The picture stands a little off its board.
from PIL import ImageDraw
S = 46


def board(name, x, y, pale, seed):
    n, f = noise(seed, 64, 64, 16)[:S, :S], noise(seed + 1, 64, 64, 6)[:S, :S]
    y0, x0 = np.mgrid[0:S, 0:S]
    img = sheet(S, S)
    ramp, base = ("plaster", 2) if pale else ("wood", 0)
    ink(img, x0 >= 0, ramp, base)
    ink(img, n > 0.6, ramp, base + 1)
    ink(img, n < 0.33, ramp, max(0, base - 1))
    for q in (15, 31): ink(img, x0 == q, ramp, max(0, base - 1) if pale else 1)
    ink(img, (f > 0.8) & (y0 > 30), "wood", 1)
    # Rain has washed the paint off along the foot.
    ink(img, y0 > 41 - 7 * n, "wood", 2 if pale else 1)
    put(name, img, x, y)


board("board_pale", 0, 136, True, 501)
board("board_dark", 47, 136, False, 511)


class Icon:
    def __init__(s): s.im = Image.new("RGBA", (S, S)); s.d = ImageDraw.Draw(s.im)
    def c(s, ramp, i): return (*R[ramp][i], 255)
    def poly(s, p, ramp, i): s.d.polygon(p, fill=s.c(ramp, i))
    def box(s, a, b, c, d, ramp, i): s.d.rectangle((a, b, c, d), fill=s.c(ramp, i))
    def oval(s, a, b, c, d, ramp, i): s.d.ellipse((a, b, c, d), fill=s.c(ramp, i))
    def line(s, p, ramp, i, w=1): s.d.line(p, fill=s.c(ramp, i), width=w)


def barrel():
    s = Icon()
    s.poly([(12, 3), (33, 3), (38, 14), (38, 31), (33, 42), (12, 42), (7, 31), (7, 14)], "wood", 0)
    s.poly([(13, 4), (32, 4), (37, 14), (37, 31), (32, 41), (13, 41), (8, 31), (8, 14)], "copper", 3)
    s.poly([(17, 4), (26, 4), (28, 14), (28, 31), (26, 41), (17, 41), (15, 31), (15, 14)], "copper", 4)
    for a, b in ((13, 9), (18, 15), (23, 22), (28, 29), (32, 35)): s.line([(a, 4), (b, 15), (b, 30), (a, 41)], "wood", 1)
    for y in (9, 31): s.box(8 if y > 9 else 9, y, 37 if y > 9 else 36, y + 4, "iron", 1); s.box(9, y, 36, y, "iron", 2)
    s.oval(20, 20, 25, 25, "wood", 0)
    return s


def shirt():
    s = Icon()
    p = [(15, 6), (31, 6), (44, 15), (39, 25), (33, 21), (33, 41), (13, 41), (13, 21), (7, 25), (2, 15)]
    s.poly(p, "cloth", 3)
    s.poly([(27, 8), (31, 6), (44, 15), (39, 25), (33, 21), (33, 41), (28, 41)], "cloth", 2)
    s.poly([(2, 15), (7, 25), (10, 23), (6, 14)], "cloth", 2)
    s.poly([(18, 6), (28, 6), (23, 15)], "wood", 0)
    s.line([(23, 15), (23, 24)], "cloth", 0)
    for a in ((17, 27, 17, 40), (22, 30, 22, 40)): s.line([a[:2], a[2:]], "cloth", 2)
    s.line([(0, 5), (45, 5)], "plaster", 1)
    for a in (14, 30): s.box(a, 2, a + 2, 9, "copper", 4)
    return s


def loaf():
    s = Icon()
    s.oval(1, 11, 44, 40, "wood", 0)
    s.box(4, 31, 41, 37, "copper", 2)
    s.oval(2, 10, 43, 37, "copper", 3)
    s.oval(5, 10, 39, 31, "copper", 4)
    for a in (9, 19, 29):
        s.poly([(a, 26), (a + 5, 13), (a + 9, 13), (a + 4, 26)], "copper", 1)
        s.poly([(a + 1, 25), (a + 5, 15), (a + 8, 14), (a + 4, 25)], "plaster", 3)
    s.box(4, 36, 41, 38, "copper", 1)
    return s


def sack():
    s = Icon()
    s.poly([(17, 12), (29, 12), (38, 23), (41, 34), (38, 42), (8, 42), (5, 34), (8, 23)], "wood", 0)
    s.poly([(18, 12), (28, 12), (36, 23), (39, 34), (36, 41), (10, 41), (7, 34), (10, 23)], "plaster", 3)
    s.poly([(26, 12), (28, 12), (36, 23), (39, 34), (36, 41), (28, 41), (32, 32)], "plaster", 2)
    s.poly([(12, 2), (19, 5), (23, 3), (27, 5), (34, 2), (29, 11), (17, 11)], "plaster", 3)
    s.poly([(27, 5), (34, 2), (29, 11), (25, 11)], "plaster", 1)
    s.box(16, 10, 30, 13, "copper", 2); s.box(16, 10, 30, 10, "copper", 4)
    for a in ((16, 20, 13, 30), (22, 18, 21, 26), (15, 34, 17, 38)): s.line([a[:2], a[2:]], "plaster", 1)
    return s


def seal():
    s = Icon()
    s.poly([(7, 3), (36, 3), (36, 31), (7, 31)], "plaster", 3)
    s.box(5, 2, 38, 5, "plaster", 1); s.box(5, 2, 38, 2, "cloth", 3)
    s.box(5, 29, 38, 32, "plaster", 1)
    s.poly([(20, 28), (27, 30), (23, 45), (18, 41), (13, 43)], "brick", 2)
    s.poly([(28, 28), (35, 28), (41, 42), (35, 41), (31, 45)], "brick", 2)
    s.oval(15, 14, 38, 37, "brick", 0)
    s.oval(16, 14, 37, 35, "brick", 3)
    s.oval(19, 17, 33, 31, "brick", 4)
    s.oval(21, 19, 31, 29, "brick", 2)
    s.poly([(26, 19), (28, 23), (31, 24), (28, 26), (26, 29), (24, 26), (21, 24), (24, 23)], "brick", 4)
    return s


def hide():
    """A whole skin laced into its frame: neck up, four legs out, tail down."""
    s = Icon()
    p = [(19, 2), (27, 2), (28, 8), (33, 9), (41, 3), (44, 8), (37, 16), (34, 22), (35, 30), (43, 38), (39, 43), (31, 37), (25, 38), (23, 45), (21, 38), (15, 37), (7, 43), (3, 38), (11, 30), (12, 22), (9, 16), (2, 8), (5, 3), (13, 9), (18, 8)]
    for a in ((0, 0, 5, 5), (45, 0, 41, 5), (0, 45, 6, 39), (45, 45, 40, 39), (0, 22, 12, 22), (45, 22, 34, 22), (23, 0, 23, 4)): s.line([a[:2], a[2:]], "plaster", 2)
    s.poly([(a, b + 1) for a, b in p], "copper", 0)
    s.poly(p, "copper", 3)
    s.poly([(27, 2), (28, 8), (33, 9), (41, 3), (44, 8), (37, 16), (34, 22), (35, 30), (43, 38), (39, 43), (31, 37), (25, 38), (29, 30), (28, 18)], "copper", 2)
    s.poly([(14, 11), (19, 9), (18, 20), (19, 33), (15, 33), (15, 22)], "copper", 4)
    s.line([(23, 6), (23, 38)], "copper", 1)
    return s


def bottle():
    s = Icon()
    s.poly([(18, 3), (28, 3), (28, 14), (35, 21), (35, 43), (11, 43), (11, 21), (18, 14)], "moss", 0)
    s.poly([(19, 6), (27, 6), (27, 15), (34, 22), (34, 42), (12, 42), (12, 22), (19, 15)], "moss", 2)
    s.poly([(26, 6), (27, 6), (27, 15), (34, 22), (34, 42), (29, 42), (29, 22), (25, 16)], "moss", 1)
    s.box(19, 1, 27, 5, "copper", 4); s.box(17, 6, 29, 8, "moss", 3)
    s.box(12, 27, 34, 36, "plaster", 3); s.box(29, 27, 34, 36, "plaster", 2)
    s.box(15, 22, 16, 25, "cloth", 3); s.box(21, 9, 22, 15, "cloth", 3)
    return s


def candle():
    s = Icon()
    for a, top, w in ((4, 23, 8), (18, 15, 10), (33, 26, 8)):
        s.box(a, top, a + w, 41, "plaster", 3); s.box(a + w - 2, top, a + w, 41, "plaster", 1)
        s.box(a, top + 3, a + 1, top + 9, "cloth", 3)
        s.box(a + w // 2, top - 3, a + w // 2, top, "wood", 0)
        c, k = a + w // 2, 1.4 if w > 9 else 1.0
        s.poly([(c, top - 3 - int(10 * k)), (c + int(3 * k), top - 3 - int(4 * k)), (c + 2, top - 2), (c - 2, top - 2), (c - int(3 * k), top - 3 - int(4 * k))], "lamp", 0)
        s.poly([(c, top - 1 - int(7 * k)), (c + 1, top - 5), (c, top - 2), (c - 1, top - 5)], "lamp", 2)
    s.box(1, 41, 44, 44, "copper", 2); s.box(1, 41, 44, 41, "copper", 4)
    return s


def bed():
    """Side view: a tall headboard on the left, a lower footboard, a pillow, and a blanket that hangs down over the side."""
    s = Icon()
    for a, b, c, d in ((1, 5, 8, 43), (38, 16, 45, 43), (6, 27, 40, 36)): s.box(a, b, c, d, "wood", 0)
    s.box(2, 6, 7, 42, "copper", 4); s.box(6, 6, 7, 42, "copper", 2); s.box(1, 4, 8, 7, "copper", 3)
    s.box(39, 17, 44, 42, "copper", 4); s.box(43, 17, 44, 42, "copper", 2); s.box(38, 15, 45, 18, "copper", 3)
    s.box(8, 30, 38, 34, "copper", 3)
    s.box(8, 23, 38, 29, "cloth", 3)
    s.poly([(8, 13), (17, 13), (20, 17), (20, 24), (8, 24)], "wood", 0)
    s.poly([(8, 14), (16, 14), (19, 17), (19, 23), (8, 23)], "cloth", 3); s.box(9, 21, 18, 23, "cloth", 2)
    s.poly([(17, 23), (23, 18), (38, 18), (38, 38), (34, 36), (30, 39), (25, 37), (21, 39), (17, 37)], "wood", 0)
    s.poly([(18, 23), (23, 19), (38, 19), (38, 36), (34, 35), (30, 38), (25, 36), (21, 38), (18, 36)], "brick", 4)
    s.poly([(18, 28), (38, 27), (38, 36), (34, 35), (30, 38), (25, 36), (21, 38), (18, 36)], "brick", 3)
    for x in (24, 31): s.line([(x, 28), (x, 36)], "brick", 1)
    s.line([(18, 23), (23, 19), (27, 19)], "plaster", 3, 2)
    return s


for k, fn in enumerate((barrel, shirt, loaf, sack, seal, hide, bottle, candle, bed)):
    im = np.array(fn().im)
    put("icon_" + fn.__name__, im, 94 + (k % 8) * 47 if k < 8 else (k - 8) * 47, 136 if k < 8 else 183)

# ---- goods: a cabbage, and iron and clay pots with patches riveted on
x0, y0 = np.meshgrid(np.arange(32), np.arange(20))
n, f = noise(601, 32, 32, 10)[:20], noise(602, 32, 32, 4)[:20]
img = sheet(32, 20)
ink(img, x0 >= 0, "moss", 3)
ink(img, n < 0.4, "moss", 2)
ink(img, (x0 % 11 == 5) & (y0 < 13), "plaster", 1)
ink(img, (y0 < 5) & (n > 0.5), "plaster", 0)
put("cabbage", img, 48, 184)
for k, (ramp, lo) in enumerate((("iron", 0), ("copper", 1))):
    x0, y0 = np.meshgrid(np.arange(64), np.arange(24))
    n, f = noise(611 + k, 64, 64, 16)[:24], noise(615 + k, 64, 64, 6)[:24]
    img = sheet(64, 24)
    ink(img, x0 >= 0, ramp, lo + 1)
    ink(img, (y0 > 2) & (y0 < 9) & (n > 0.35), ramp, min(lo + 2, len(R[ramp]) - 1))
    ink(img, y0 > 17 - 5 * n, ramp, lo)
    ink(img, y0 > 21 - 4 * n, "stone", 0)
    ink(img, f > 0.82, ramp, lo)
    for a, b, c, d in ((9, 6, 21, 15), (40, 9, 50, 17)):
        box = (x0 >= a) & (x0 < c) & (y0 >= b) & (y0 < d)
        ink(img, box, "cloth" if k else "copper", 2 if k else 3)
        ink(img, box & ((y0 == d - 1) | (x0 == c - 1)), "iron", 0)
        ink(img, box & (x0 % 4 == a % 4) & ((y0 == b + 1) | (y0 == d - 3)), "iron", 0)
    put("pot_" + ("iron", "copper")[k], img, 81 + k * 65, 184)


img = sheet(48, 40)
n, f = noise(631, 48, 40, 12), noise(632, 48, 40, 5)
ink(img, n >= 0, "mud", 1)
ink(img, n > 0.55, "mud", 0)
ink(img, f > 0.78, "wood", 2)
ink(img, n < 0.2, "stone", 0)
put("mud", img, 212, 184)

# ---- the gutter where it runs through the mud: brown stones, trodden slabs, brown-black water
W, D = 128, 24
for k, seed in enumerate((701, 717)):
    n, f, big = noise(seed, W, 128, 18)[:D], noise(seed + 1, W, 128, 6)[:D], noise(seed + 2, W, 128, 44)[:D]
    img = sheet(W, D)
    ink(img, f >= -1, "mud", 1)
    ink(img, n > 0.5, "plaster", 0)
    ink(img, (n > 0.72) & (f > 0.4), "plaster", 1)
    ink(img, n < 0.38, "wood", 1)
    ink(img, big + 0.3 * (f - 0.5) > 0.66, "mud", 0)
    ink(img, f < 0.16, "wood", 0)
    put("gutmud_" + "ab"[k], img, k * 128, 232)
img = sheet(128, 8)
f, n = noise(731, 128, 128, 8)[:8], noise(732, 128, 128, 26)[:8]
ink(img, f >= -1, "plaster", 0)
ink(img, n < 0.5, "mud", 1)
ink(img, f < 0.25, "wood", 1)
put("gutmud_edge", img, 256, 232)
W, D = 128, 22
y0, x0 = np.mgrid[0:D, 0:W]
for k, (seed, silt) in enumerate(((741, 0.25), (757, 0.55))):
    n, f, big = noise(seed, W, 128, 24)[:D], noise(seed + 1, W, 128, 7)[:D], noise(seed + 2, W, 128, 42)[:D]
    img = sheet(W, D)
    ink(img, y0 >= 0, "wood", 0)
    ink(img, y0 < 4, "mud", 0)
    ink(img, (y0 < 4) & ((x0 + seed) % 41 < 1), "wood", 0)
    bank = 21.5 - y0 - 12 * silt * (0.1 + big * 1.5)
    ink(img, (y0 >= 7) & (bank < 2), "mud", 0)
    ink(img, (y0 >= 7) & (bank < 0.4), "mud", 1)
    ink(img, (y0 > 9) & (y0 < 16) & (bank > 4) & (big + 0.5 * (n - 0.5) > 0.6), "mud", 0)
    ink(img, (y0 > 10) & (y0 < 13) & (bank > 5) & (big + 0.5 * (n - 0.5) > 0.76), "wood", 1)
    put("bed_" + "ef"[k], img, 256 + k * 128, 242)
w, h = 96, 84
n, f, big = noise(771, w, h, 26), noise(772, w, h, 7), noise(773, w, h, 52)
img = sheet(w, h)
tread = 0.45 * big + 0.55 * n + 0.16 * (f - 0.5)
ink(img, tread > -1, "plaster", 0)
ink(img, tread > 0.6, "plaster", 1)
ink(img, tread < 0.42, "mud", 1)
ink(img, tread < 0.28, "mud", 0)
ink(img, f < 0.1, "wood", 1)
put("slab_m", img, 0, 266)

# ---- the tannery: a raw skin laced out flat, wet hides that hang, and what is in the vats
w, h = 72, 76
im = Image.new("RGBA", (w, h)); d = ImageDraw.Draw(im)
p = [(30, 1), (42, 1), (44, 10), (54, 12), (67, 3), (71, 9), (61, 24), (57, 36), (59, 50), (71, 65), (65, 73), (50, 63), (40, 66), (37, 75), (33, 66), (22, 63), (7, 73), (1, 65), (13, 50), (15, 36), (11, 24), (1, 9), (5, 3), (18, 12), (28, 10)]
d.polygon(p, fill=(255, 0, 0, 255))
m = np.array(im)[..., 0] > 0
x0, y0 = np.meshgrid(np.arange(w), np.arange(h))
n, f = noise(801, w, h, 22), noise(802, w, h, 6)
img = sheet(w, h)
ink(img, m, "plaster", 2)
ink(img, m & (n + 0.35 * (1 - abs(x0 - 34) / 30) > 0.72), "plaster", 3)
ink(img, m & (n < 0.3), "copper", 2)
rim = m & ~(np.roll(m, 3, 0) & np.roll(m, -3, 0) & np.roll(m, 3, 1) & np.roll(m, -3, 1))
ink(img, rim, "copper", 2)
ink(img, m & ~(np.roll(m, 1, 0) & np.roll(m, -1, 0) & np.roll(m, 1, 1) & np.roll(m, -1, 1)), "copper", 0)
ink(img, m & (abs(x0 - 36) < 1) & (y0 > 8) & (y0 < 62) & (f > 0.4), "plaster", 1)
put("skin", img, 98, 266)
w, h = 48, 64
x0, y0 = np.meshgrid(np.arange(w), np.arange(h))
n, f, fold = noise(811, w, h, 20), noise(812, w, h, 6), noise(813, w, 8, 12)[0][x0]
img = sheet(w, h)
m = (y0 < 52 + 12 * noise(814, w, 8, 14)[0][x0]) & ((x0 > 2 + 3 * f) & (x0 < w - 3 - 3 * f) | (y0 > 40))
v = 1.4 + (fold - 0.5) * 2.6 + (n - 0.5)
for k in range(3): ink(img, m & (np.clip(v, 0, 2).astype(int) == k), *(("copper", 2), ("plaster", 1), ("plaster", 2))[k])
ink(img, m & (v > 2.3), "plaster", 3)
ink(img, m & (y0 > 54), "copper", 1)
put("drape", img, 172, 266)
for k, (seed, a, b, c) in enumerate(((821, ("copper", 0), ("wood", 0), ("wood", 2)), (833, ("wood", 0), ("mud", 0), ("mud", 1)))):
    s_ = 64
    n, f, big = noise(seed, s_, s_, 20), noise(seed + 1, s_, s_, 7), noise(seed + 2, s_, s_, 34)
    img = sheet(s_, s_)
    ink(img, n >= 0, *a)
    ink(img, n < 0.45, *b)
    ink(img, (big > 0.6) & (n > 0.5), "copper", 1)
    ink(img, (big > 0.72) & (f > 0.62), *c)
    put("liquor_" + "ab"[k], img, 222 + k * 66, 266)

# ---- the yards: trodden muck, coal, tallow
w, h = 64, 48
n, f, big = noise(841, w, h, 14), noise(842, w, h, 5), noise(843, w, h, 30)
img = sheet(w, h)
ink(img, n >= 0, "mud", 1)
ink(img, n < 0.4, "mud", 0)
ink(img, (n > 0.62), "wood", 2)
ink(img, (big > 0.66) & (f > 0.5), "plaster", 0)
ink(img, f < 0.12, "wood", 0)
put("heap_muck", img, 356, 266)
n, f = noise(851, w, h, 9), noise(852, w, h, 5)
img = sheet(w, h)
ink(img, n >= 0, "iron", 0)
ink(img, n < 0.42, "stone", 0)
ink(img, n > 0.64, "iron", 1)
ink(img, (n > 0.74) & (f > 0.55), "iron", 2)
put("heap_coal", img, 422, 266)
img = sheet(20, 24)
x0, y0 = np.meshgrid(np.arange(20), np.arange(24))
f = noise(861, 20, 24, 5)
ink(img, x0 >= 0, "plaster", 3)
ink(img, x0 % 10 > 6, "plaster", 2)
ink(img, x0 % 10 < 2, "cloth", 3)
ink(img, (y0 < 3) & (f > 0.4), "plaster", 1)
put("tallow", img, 356, 316)

for v in R.values(): used.update(v)
bad = {tuple(c) for c in atlas[atlas[..., 3] > 0][:, :3]} - used
print("colours off the list:", len(bad), "regions", len(regions), "lowest row", max(r[1] + r[3] for r in regions.values()))
Image.fromarray(atlas).save(HERE / "atlas_trades.png")
json.dump(regions, open(HERE / "regions_trades.json", "w"))
