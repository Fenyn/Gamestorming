"""Dirt on the lower ward's ground, painted from its map picture (assets/world/screens/w1_ward.txt).
  assets/textures/terrain/ward/w1_dirt.png         soot along the walls, mud tracks, puddles and scraps; GroundSheet lays it over the paving
  assets/textures/terrain/ward/w1_reach.png        how far each spot lies from ground the party walks; cut_room.gdshader darkens by it
  assets/textures/terrain/ward/cut_planks.png      the floor of a cut house, from the timber houses' own boards
  assets/textures/terrain/ward/drain_scum.png      the skin on the drain's water
  assets/textures/terrain/ward/fill_stone.png      the wall beside the wide stair
  assets/textures/terrain/ward/smoke_puff.png      one puff of chimney smoke
Run it before the map is painted, then import."""
import json, os
import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", ".."))
OUT = os.path.join(ROOT, "assets", "textures", "terrain", "ward")
PX = 64
rng = np.random.default_rng(7)
rows = open(os.path.join(ROOT, "assets/world/screens/w1_ward.txt"), encoding="utf-8").read().split("\n\n")[1].rstrip("\n").split("\n")  # the heights stand under a second empty line
H, W = len(rows), 47
grid = [r.ljust(W) for r in rows]
SOOT, DAMP, MUD, MUD_WET, PUDDLE, SKY = (17, 17, 15), (24, 27, 24), (50, 40, 29), (33, 27, 20), (20, 25, 25), (92, 100, 92)


def noise(shape, cell):
    """Smooth noise from 0 to 1 with blotches about cell pixels wide."""
    h, w = shape
    g = rng.random((h // cell + 3, w // cell + 3))
    y, x = np.arange(h) / cell, np.arange(w) / cell
    yi, xi = y.astype(int), x.astype(int)
    fy, fx = (y - yi)[:, None], (x - xi)[None]
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    a, b, c, d = g[yi][:, xi], g[yi][:, xi + 1], g[yi + 1][:, xi], g[yi + 1][:, xi + 1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def reach(px, solid, most):
    """Metres from every pixel to the nearest tile for which solid is true, up to most."""
    y, x = (np.arange(H * px) + 0.5) / px, (np.arange(W * px) + 0.5) / px
    out = np.full((H * px, W * px), float(most))
    m = int(most) + 1
    for j in range(H):
        for i in range(W):
            if not solid(grid[j][i]): continue
            y0, y1, x0, x1 = max(0, j - m) * px, min(H, j + 1 + m) * px, max(0, i - m) * px, min(W, i + 1 + m) * px
            dy = np.maximum(np.maximum(j - y[y0:y1], y[y0:y1] - j - 1), 0)[:, None]
            dx = np.maximum(np.maximum(i - x[x0:x1], x[x0:x1] - i - 1), 0)[None]
            out[y0:y1, x0:x1] = np.minimum(out[y0:y1, x0:x1], np.hypot(dx, dy))
    return out


def dirt():
    shape = (H * PX, W * PX)
    img = np.zeros(shape + (4,), np.uint8)
    y, x = np.mgrid[0:shape[0], 0:shape[1]] / PX

    def lay(mask, colour, alpha):
        """Over what is there already."""
        a0, c0 = img[mask, 3:4] / 255, img[mask, :3].astype(float)
        a = alpha + a0 * (1 - alpha)
        img[mask, :3] = ((np.array(colour) * alpha + c0 * a0 * (1 - alpha)) / a).round()
        img[mask, 3:4] = (a * 255).round()
    wall = reach(PX, lambda c: c == "#", 3)
    big, mid, fine = noise(shape, 90), noise(shape, 26), noise(shape, 7)
    rough = 0.5 * big + 0.32 * mid + 0.18 * fine
    paved = np.kron(np.array([[c in ":A" for c in r] for r in grid]), np.ones((PX, PX), bool)).astype(bool)
    # Soot and damp, darkest at the foot of the walls.
    lay(wall < 0.25 + 2.6 * (rough - 0.25), SOOT, 0.22)
    lay(wall < 0.1 + 1.9 * (rough - 0.3), DAMP, 0.32)
    lay(wall < 0.05 + 1.1 * (rough - 0.34), SOOT, 0.5)
    # Trodden dirt lies in blotches over the open paving.
    lay(paved & (0.6 * mid + 0.4 * big > 0.62), SOOT, 0.2)
    lay(paved & (0.55 * noise(shape, 40) + 0.45 * fine > 0.63), MUD, 0.3)
    # Carts come in from the east, stop at the store and go on west with coal. Feet carry mud from the lanes.
    ways = [[(41, 22.35), (31, 22.4), (22, 22.5), (9, 22.4), (6.6, 23.6), (6.1, 28.2)], [(33.9, 24.5), (33.8, 21), (34.6, 18), (35.6, 16.8)], [(23.8, 29.5), (23.8, 27), (22.8, 23.5)]]
    wobble = (noise(shape, 120) - 0.5) * 0.9
    for way in ways:
        far = np.full(shape, 9.0)
        for (ax, az), (bx, bz) in zip(way, way[1:]):
            dx, dz = bx - ax, bz - az
            t = np.clip(((x - ax) * dx + (y - az) * dz) / (dx * dx + dz * dz), 0, 1)
            far = np.minimum(far, np.hypot(x - ax - t * dx, y - az - t * dz))
        far = np.abs(far + wobble * 0.5)
        rut = np.abs(far - 0.55)
        lay(paved & (rut < 0.05 + 0.24 * (mid - 0.3)) & (fine > 0.28), MUD, 0.42)
        lay(paved & (rut < 0.02 + 0.12 * (mid - 0.35)) & (fine > 0.4), MUD_WET, 0.45)
    # Mud trodden over the line where the paving stops.
    pave = reach(PX, lambda c: c in ":A", 3)
    lay(~paved & (pave < 0.95 * (rough + 0.1)), MUD, 0.8)
    lay(~paved & (pave < 0.8 * mid), MUD_WET, 0.45)
    # Mud creeps out of the lanes over the edge of the paving.
    earth = reach(PX, lambda c: c in ",BCD", 3)
    lay(paved & (earth < 1.7 * (rough - 0.22)), MUD, 0.55)
    lay(paved & (earth < 0.8 * (rough - 0.26)), MUD, 0.7)
    # Coal dust from the store to the coal yard's gate, thicker to the west.
    lane = np.clip(1.5 - np.abs(y - 22.5), 0, 1) * np.clip((31 - x) / 20, 0, 1) * (x > 8) * (y > 21) + np.clip(3.2 - np.hypot(x - 6.3, (y - 26) * 0.7), 0, 1) * (x <= 10)
    # Feet carry it up the forge alley, less with every step.
    lane = np.maximum(lane, np.minimum(np.clip((y - 16.5) / 5, 0, 0.8), np.clip((23.5 - y) / 2.5, 0, 0.8)) * np.clip((11.9 - x) / 0.9, 0, 1) * (x > 8))
    thin = np.clip(lane * 4, 0, 1)
    lay((lane > 0) & (rough < (0.36 + 0.42 * lane) * thin), (15, 15, 16), 0.42)
    lay((lane > 0) & (rough < (0.2 + 0.36 * lane) * thin), (9, 9, 11), 0.66)
    lay((lane > 0.15) & (noise(shape, 3) > 0.86 - 0.12 * lane), (8, 8, 10), 0.9)
    # Puddles: middle, half width and half depth in metres.
    # The street kit's puddle models lie in the other hollows (DIRT in blocks/build_blocks.py).
    for px, pz, rw, rd in ((25.2, 20.0, 0.6, 0.35), (11.8, 21.9, 0.7, 0.4), (37.2, 21.7, 0.8, 0.35), (33.0, 16.4, 0.5, 0.6), (9.2, 13.0, 0.45, 0.9), (5.6, 25.4, 0.9, 0.6), (34.2, 31.4, 0.9, 0.5), (23.9, 9.6, 0.6, 0.35)):
        d = np.hypot((x - px) / rw, (y - pz) / rd) + (mid - 0.5) * 0.9 + (fine - 0.5) * 0.25
        lay(d < 1.18, DAMP, 0.4); lay(d < 0.95, PUDDLE, 0.86)
        # One or two short glints, of uneven length.
        for k in range(rng.integers(1, 3)):
            gx, gz, long = px + rw * rng.uniform(-0.45, 0.15), pz + rd * rng.uniform(-0.45, 0.35), rng.uniform(0.08, 0.26)
            lay((d < 0.8) & (x >= gx) & (x < gx + long) & (np.abs(y - gz) < 0.016), SKY, 0.45)
    # Scraps by the walls: straw, peel, splinters, coal.
    spots = np.argwhere((wall[::4, ::4] > 0.08) & (wall[::4, ::4] < 0.75)) * 4
    for j, i in spots[rng.choice(len(spots), 620, replace=False)]:
        c = [(98, 80, 46), (72, 60, 40), (30, 28, 26), (84, 86, 66), (88, 58, 36)][rng.integers(5)]
        w, h = [(4, 1), (1, 4), (3, 2), (2, 2), (6, 1)][rng.integers(5)]
        img[j:j + h, i:i + w] = (*c, 235)
    img[~np.kron(np.array([[c not in "~ " for c in r] for r in grid]), np.ones((PX, PX), bool)).astype(bool)] = 0
    Image.fromarray(img).save(os.path.join(OUT, "w1_dirt.png"))


def small():
    near = reach(8, lambda c: c not in "# ", 6) / 6
    Image.fromarray((near * 255).astype(np.uint8)).save(os.path.join(OUT, "w1_reach.png"))
    atlas, regions = Image.open(os.path.join(ROOT, "tools/art/lower_ward/timber/atlas.png")).convert("RGB"), json.load(open(os.path.join(ROOT, "tools/art/lower_ward/timber/regions.json")))
    planks = Image.new("RGB", (128, 64))
    for k, n in enumerate(("boards_a", "boards_b")):
        a, b, c, d = regions[n]; planks.paste(atlas.crop((a, b, a + c, b + d)), (64 * k, 0))
    planks.save(os.path.join(OUT, "cut_planks.png"))
    # A plain stone wall for the filler beside the wide stair.
    x0, y0, w, h = json.load(open(os.path.join(ROOT, "tools/art/lower_ward/stone/regions.json")))["stone_shade_ab"]
    both = Image.open(os.path.join(ROOT, "tools/art/lower_ward/stone/atlas.png")).convert("RGB").crop((x0, y0, x0 + w, y0 + h))
    stone = Image.new("RGB", (128, 128)); stone.paste(both, (0, 0)); stone.paste(both.crop((64, 0, 128, 64)), (0, 64)); stone.paste(both.crop((0, 0, 64, 64)), (64, 64))
    stone.save(os.path.join(OUT, "fill_stone.png"))
    # The drain is 3 by 6 metres of near-black water. A thin scum lies along its sides, with four faint glints between.
    shape = (6 * PX, 3 * PX)
    y, x = np.mgrid[0:shape[0], 0:shape[1]] / PX
    side = np.minimum(x, 3 - x)
    n, f = 0.6 * noise(shape, 30) + 0.4 * noise(shape, 8), noise(shape, 5)
    img = np.zeros(shape + (4,), np.uint8)
    img[side < 0.62 * (n - 0.2)] = (30, 28, 19, 200)
    img[side < 0.42 * (n - 0.25)] = (43, 42, 26, 230)
    img[(side < 0.3 * (n - 0.25)) & (f > 0.55)] = (54, 53, 33, 235)
    for gx, gy, long in ((1.0, 0.9, 0.3), (1.9, 2.5, 0.42), (0.8, 3.9, 0.26), (1.7, 5.2, 0.34)):
        img[int(gy * PX):int(gy * PX) + 2, int(gx * PX):int((gx + long) * PX)] = (62, 66, 60, 170)
        img[int(gy * PX) + 3:int(gy * PX) + 4, int((gx + 0.12) * PX):int((gx + long + 0.1) * PX)] = (62, 66, 60, 110)
    Image.fromarray(img).save(os.path.join(OUT, "drain_scum.png"))
    s = 48
    y, x = (np.mgrid[0:s, 0:s] + 0.5) / s - 0.5
    d = np.hypot(x, y) * 2 + (noise((s, s), 9) - 0.5) * 0.75
    a = np.clip((1 - d) * 1.5, 0, 1)
    img = np.full((s, s, 4), 255, np.uint8); img[..., 3] = np.floor(a * 6) / 6 * 255
    Image.fromarray(img).save(os.path.join(OUT, "smoke_puff.png"))


dirt(); small()
