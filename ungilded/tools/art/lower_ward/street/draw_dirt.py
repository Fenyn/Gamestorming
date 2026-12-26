"""Paint the ward's second street atlas, 512 x 512, 64 pixels to a metre: dirt that lies on the paving and the walls, a tarpaulin and sheet tin.

    python draw_dirt.py

Only the ward's palette. Dirt lets the paving show through, in a few flat steps of alpha. Writes atlas_dirt.png and regions_dirt.json.
The heights and the materials are in dirt.gd.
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


# ---- grime along the foot of a wall. The wall is at the top edge, and the ends join.
W, D = 128, 72
run, bits = 0.65 * noise(3, W, 128, 24) + 0.35 * noise(4, W, 128, 9), noise(5, W, 128, 13)
deep = noise(6, W, 128, 40)


def grime(s, d):
    """s: pixels along the wall, d: pixels from it."""
    s, dd = s.astype(int) % W, np.clip(d.astype(int), 0, 127)
    reach, b, big = run[(dd // 3) % 128, s], bits[dd, s], deep[0, s]
    img = np.zeros(s.shape + (4,), np.uint8)
    lay(img, d < 16 + 58 * reach * (0.5 + 0.7 * big), "stone", 0, 112)
    lay(img, d < 12 + 44 * reach * (0.4 + 0.8 * big), "stone", 0, 178)
    lay(img, d < 11 + 36 * (reach - 0.12) * (0.3 + big), "mud", 0, 210)
    mud = d < 13 + 46 * (reach - 0.24) * (0.3 + big)
    lay(img, mud, "mud", 0, 236)
    lay(img, mud & (b > 0.56), "mud", 1, 236)
    lay(img, mud & (b < 0.24), "stone", 0, 236)
    img[d >= D - 2] = 0
    return img


x, y = grid(W, D)
put("grime", grime(x, y - 1), 0, 0)
x, y = grid(80, 80)
put("grime_in", np.where((x >= y)[..., None], grime(x + 48, y - 1), grime(80 - y, x - 1)), 128, 0)
x, y = grid(D, D)
a = np.arctan2(y, x)
put("grime_out", grime(20 * np.sin(2 * a) - 1, np.hypot(x, y) - 1), 208, 0)


# ---- puddles
def puddle(w, h, seed):
    x, y = grid(w, h)
    n, f, wide = noise(seed, 128, 128, 26)[:h, :w], noise(seed + 1, 128, 128, 10)[:h, :w], noise(seed + 2, 128, 128, 34)[:h, :w]
    d = np.hypot((x - w / 2) / (w / 2), (y - h / 2) / (h / 2)) + (n - 0.5) * 0.52 + (f - 0.5) * 0.16
    img = sheet(w, h)
    lay(img, d < 0.9, "stone", 0, 128)
    lay(img, d < 0.79, "wood", 0, 200)
    water = d < 0.68
    lay(img, water, "stone", 0, 255)
    # The sky lies in it as one or two broad dull shapes.
    lay(img, (d < 0.6) & (wide + 0.25 * (n - 0.5) > 0.66), "stone", 1, 255)
    # Oil: thin rings of dull colour round one spot.
    t = np.hypot(x - w * 0.36, (y - h * 0.62) * 1.7) / h + (n - 0.5) * 0.75 + (f - 0.5) * 0.2
    for lo, hi, ramp, step in ((0.05, 0.13, "cloth", 0), (0.13, 0.19, "copper", 0), (0.26, 0.31, "moss", 2)):
        lay(img, (d < 0.6) & (t >= lo) & (t < hi) & (wide < 0.66), ramp, step, 255)
    # The light catches the far rim only, in broken lengths.
    rim = water & ~np.roll(water, 2, 0)
    lay(img, rim & (f > 0.42), "stone", 3, 255)
    lay(img, rim & (f > 0.6), "stone", 4, 255)
    return img


put("puddle_a", puddle(104, 66, 11), 0, 82)
put("puddle_b", puddle(70, 56, 25), 104, 82)
put("puddle_c", puddle(42, 32, 38), 176, 82)

# ---- two wheel ruts with footprints between them, along x. The ends join.
W, H = 192, 88
x, y = grid(W, H)
n, f, big = noise(51, W, H, 24), noise(52, W, H, 7), noise(53, W, H, 48)
img = sheet(W, H)
wander = 3 * np.sin(x / W * 2 * np.pi) + 2 * np.sin(x / W * 6 * np.pi + 1)
off = np.minimum(abs(y - 17 - wander), abs(y - 71 - wander * 0.8))
lay(img, (abs(y - 44 - wander) < 26 + 14 * (n - 0.3)) & (0.6 * n + 0.4 * f > 0.47), "mud", 1, 118)
lay(img, off < 7 + 11 * (n - 0.3), "mud", 0, 160)
lay(img, off < 4 + 9 * (n - 0.35), "mud", 1, 236)
lay(img, (off < 5 + 9 * (n - 0.4)) & (off > 3.4) & (f > 0.66), "wood", 2, 236)
lay(img, off < 2.6 + 2 * (n - 0.5), "mud", 0, 255)
lay(img, (off < 1.6) & (big > 0.55), "stone", 1, 255)
boot = ["..####..##", ".######.###", "########.###", "########.###", ".######.###", "..####..##."]
for k, (bx, by, flip) in enumerate(((10, 33, 0), (41, 45, 1), (62, 36, 0), (97, 50, 1), (119, 38, 0), (155, 48, 1))):
    for j, row in enumerate(boot):
        for i, c in enumerate(row):
            if c == "#": img[by + (5 - j if flip else j) + int(wander[0, bx]), (bx + i) % W] = (*R["mud"][0], 214)
put("track", img, 0, 152)


# ---- cobbles gone, mud in the hole
def gap(seed, holes, left):
    """holes: the cobbles that are gone, by row and place in the row. left: loose ones that lie askew."""
    s = 72
    x, y = grid(s, s)
    n, f = noise(seed, 72, 72, 18), noise(seed + 1, 72, 72, 6)
    d = np.full((s, s), 99.0)
    for r, c in holes:
        cx, cy = 9 + c * 18 + (r % 2) * 9, 9 + r * 13.5
        d = np.minimum(d, np.hypot(np.maximum(0, abs(x - cx) - 5), np.maximum(0, abs(y - cy) - 3)) - 4.6 - 3 * (f - 0.4))
    img = sheet(s, s)
    lay(img, d < 5 * n + 1, "mud", 1, 128)
    hole = d < 0
    lay(img, hole, "mud", 1)
    lay(img, hole & (n > 0.66), "wood", 2)
    lay(img, hole & (f > 0.7), "mud", 0)
    lay(img, hole & (n < 0.36), "stone", 0)
    lay(img, hole & (n < 0.26), "stone", 1)
    # The far side stands in shade, the near side shows the cut edge of the next stones.
    lay(img, hole & ~np.roll(hole, 4, 0), "mud", 0)
    lay(img, hole & ~np.roll(hole, 3, 1), "mud", 0)
    edge = ~hole & np.roll(hole, 2, 0) & (f > 0.35)
    lay(img, edge, "stone", 3)
    for cx, cy, turn in left:
        u, v = (x - cx) * np.cos(turn) + (y - cy) * np.sin(turn), (y - cy) * np.cos(turn) - (x - cx) * np.sin(turn)
        q = np.maximum(abs(u) / 8, abs(v) / 6) + 0.25 * np.maximum(0, abs(u) / 8 + abs(v) / 6 - 1.3)
        lay(img, np.roll(q < 1.08, 3, 0), "mud", 0)
        lay(img, q < 1, "stone", 2)
        lay(img, (q < 0.82) & (v < 3), "stone", 3)
        lay(img, (q < 0.8) & (v < -2.5), "stone", 4)
    return img


put("gap_a", gap(71, [(0, 1), (0, 2), (1, 0), (1, 1), (1, 2), (2, 1), (2, 2), (3, 0), (3, 1), (3, 2), (4, 2)], [(22, 42, 0.5)]), 192, 152)
put("gap_b", gap(83, [(1, 1), (1, 2), (2, 1), (2, 2), (3, 1), (3, 2), (4, 2), (3, 0)], [(50, 24, -0.4), (28, 57, 0.9)]), 264, 152)


# ---- soot that has run down a wall from the top edge
def soot(w, h, seed):
    x, y = grid(w, h)
    col, fine = noise(seed, w, 8, 13)[0][x.astype(int)], noise(seed + 1, w, h, 12)
    side = 1 - abs(x - w / 2) / (w / 2)
    img = sheet(w, h)
    for share, alpha in ((1.0, 122), (0.76, 178), (0.46, 226)):
        edge = side + 0.35 * (fine - 0.5) > (1 - share) * 0.55 + 0.08 + 0.3 * y / h
        far = h * share * (0.2 + 0.85 * col) * np.minimum(1, 0.3 + 1.1 * side) + 10 * (fine - 0.5)
        lay(img, edge & (y < far) & (y > 9 * (1 - side) ** 2 * (1 + fine) + (1 - share) * 9), "stone" if alpha < 200 else "moss", 0, alpha)
    return img


put("soot_a", soot(60, 128, 91), 352, 0)
put("soot_b", soot(80, 256, 97), 416, 0)

# ---- a patched, sooty tarpaulin with a torn hem at the bottom edge
w, h = 112, 80
x, y = grid(w, h)
n, f = noise(101, w, h, 28), noise(102, w, h, 9)
fold = noise(103, w, 8, 14)[0][x.astype(int)]
v = 1.1 + (n - 0.5) * 2.2 + (fold - 0.5) * 1.6 - np.maximum(0, y - 54) * 0.03
img = sheet(w, h)
for k in range(4): lay(img, (np.clip(v, 0, 3).astype(int) == k), *(("wood", 1), ("plaster", 0), ("plaster", 1), ("plaster", 2))[k])
for a, b, c, d, ramp, s in ((12, 14, 40, 38, "brick", 2), (66, 34, 92, 60, "cloth", 1), (84, 6, 104, 22, "wood", 2)):
    box = (x >= a) & (x < c) & (y >= b) & (y < d)
    lay(img, box, ramp, s); lay(img, box & (n > 0.6), ramp, s - 1)
    ring = box & ~((x >= a + 2) & (x < c - 2) & (y >= b + 2) & (y < d - 2))
    lay(img, ring, "wood", 0)
    lay(img, ring & (((x + y) // 4 % 3) == 0), "plaster", 2)
img[y > h - 3 - 15 * np.maximum(0, noise(104, w, 8, 11)[0][x.astype(int)] - 0.3)] = 0
img[np.hypot((x - 53) / 5, (y - 50) / 8) + (f - 0.5) * 0.8 < 0.8] = 0
put("tarp", img, 0, 244)

# ---- ribbed sheet tin, rust from the nails and the low edge
w, h = 64, 72
x, y = grid(w, h)
n, f = noise(111, w, h, 22), noise(112, w, h, 8)
img = sheet(w, h)
rib = (x.astype(int) // 2) % 5
lay(img, rib >= 0, "stone", 3)
lay(img, (rib == 0), "stone", 1)
lay(img, (rib == 3) & (n < 0.6), "stone", 4)
lay(img, (rib == 1) | (n > 0.78), "stone", 2)
rust = 0.6 * n + 0.4 * f + np.maximum(0, y - 48) * 0.012
lay(img, rust > 0.62, "copper", 1)
lay(img, (rust > 0.62) & (rib == 0), "copper", 0)
lay(img, rust > 0.76, "copper", 2)
img[(y > 60) & (np.hypot((x - 46) / 9, (y - 71) / 8) + (f - 0.5) * 0.7 < 0.9)] = 0
put("sheet_tin", img, 112, 244)

Image.fromarray(atlas).save(HERE / "atlas_dirt.png")
(HERE / "regions_dirt.json").write_text(json.dumps(regions), encoding="utf-8")
ok = {c for r in R.values() for c in r}
print(len(regions), "regions | colours off the list:", len({tuple(int(v) for v in c[:3]) for c in np.unique(atlas.reshape(-1, 4), axis=0) if c[3]} - ok))
bg = Image.new("RGBA", (512, 512), (62, 72, 71, 255)); bg.alpha_composite(Image.fromarray(atlas)); bg.crop((0, 0, 512, 320)).resize((1536, 960), 0).convert("RGB").save(HERE / "atlas_dirt_view.png")
