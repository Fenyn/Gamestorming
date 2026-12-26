"""Draw the hall's symbol (scenes/props/sewer_sigil.tscn) as grooves cut in a round stone set in the wall.

    python tools/art/draw_sigil.py        from the ungilded folder

Reads the symbol's lines from assets/sprites/decor/sewer/sigil.png and writes beside it
  sigil_stone.png     the stone, on the locked palette below
  sigil_stone_n.png   its normals, green up
  sigil_flow.png      data for sigil_stone.gdshader: red, when the light reaches the nearest groove (0 first,
                      255 last); green, 255 in a groove; blue, distance to a groove (255 = REACH pixels)
The light enters at the ring's foot, runs up both sides and along the star, and the eye fills last."""
import heapq, math, random
import numpy as np
from PIL import Image

DIR = "assets/sprites/decor/sewer/"
N, R = 140, 67.0
REACH = 14.0
EYE_FROM = 0.84          # share of the run at which the eye begins to fill
PALETTE = {"void": "#0b0908", "floor": "#16120f", "deep": "#2b2621", "dark": "#48413a",
           "low": "#5b534a", "mid": "#6b6258", "high": "#7c7266", "lip": "#a59987"}
P = {k: tuple(int(v[i:i + 2], 16) for i in (1, 3, 5)) for k, v in PALETTE.items()}

src = np.array(Image.open(DIR + "sigil.png").convert("RGBA"))[:, :, 3] > 100
groove = np.zeros((N, N), bool)
off = (N - src.shape[0]) // 2
groove[off:off + src.shape[0], off:off + src.shape[1]] = src
yy, xx = np.mgrid[0:N, 0:N]
c = (N - 1) / 2
rad = np.hypot(xx - c, yy - c)
ang = np.arctan2(yy - c, xx - c)
rng = random.Random(9)

# The outline, with a few chips out of the edge.
edge = np.full((N, N), R)
for _ in range(9):
    a, w, d = rng.uniform(-math.pi, math.pi), rng.uniform(.03, .08), rng.uniform(1.0, 2.6)
    edge -= d * np.clip(1 - np.abs(np.angle(np.exp(1j * (ang - a)))) / w, 0, 1)
stone = rad <= edge


def noise(cell, seed):
    g = np.random.default_rng(seed).random((N // cell + 3, N // cell + 3))
    x, y = xx / cell, yy / cell
    i, j = x.astype(int), y.astype(int)
    u, v = x - i, y - j
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    return (g[j, i] * (1 - u) + g[j, i + 1] * u) * (1 - v) + (g[j + 1, i] * (1 - u) + g[j + 1, i + 1] * u) * v


# Two old cracks from the edge, drawn as one-pixel walks that stop at the first groove.
crack = np.zeros((N, N), bool)
for a0, turn in ((-0.35, 2.75), (2.25, -0.75)):
    x, y, h = c + (R - 1) * math.cos(a0), c + (R - 1) * math.sin(a0), a0 + math.pi + .3
    for step in range(26):
        ix, iy = round(x), round(y)
        if not (0 <= ix < N and 0 <= iy < N) or (step > 9 and groove[iy, ix]):
            break
        crack[iy, ix] = True
        h += rng.uniform(-.5, .5)
        x, y = x + math.cos(h), y + math.sin(h)

tone = .62 * noise(11, 3) + .38 * noise(4, 5) - .10 * np.clip((rad - 45) / 22, 0, 1)
art = np.zeros((N, N, 4), np.uint8)
def put(mask, name): art[mask] = (*P[name], 255)
def shift(m, dx, dy): return np.roll(np.roll(m, dy, 0), dx, 1)

put(stone, "mid")
put(stone & (tone < .43), "low")
put(stone & (tone < .27), "dark")
put(stone & (tone > .62), "high")
# Pecked tool marks.
pecks = np.random.default_rng(12).random((N, N)) > .985
put(stone & pecks, "dark")
put(stone & shift(pecks, 0, 1) & (tone > .4), "high")
# The rim: lit from above, dark below, with a joint of shadow round it.
rim = stone & (rad > edge - 2)
put(rim & (yy < c), "high")
put(rim & (yy < c) & (rad > edge - 1), "lip")
put(rim & (yy >= c), "deep")
put(crack & stone, "deep")
put(shift(crack, 0, 1) & stone & ~crack, "high")
# Grooves: worn dark stone beside them, a black floor, shadow under the upper lip, light on the lower one.
near = shift(groove, 0, -1) | shift(groove, -1, 0) | shift(groove, 1, 0)
put(near & stone & ~groove & (tone < .5), "low")
put(shift(groove, 0, 1) & stone & ~groove, "lip")
put(shift(groove, 1, 1) & stone & ~groove & ~shift(groove, 0, 1) & (tone > .35), "high")
put(groove, "floor")
put(groove & ~shift(groove, 0, 1), "void")
wide = groove & shift(groove, 0, 1) & shift(groove, 0, -1)
put(groove & ~shift(groove, 0, -1) & shift(groove, 0, 1) & shift(groove, 0, 2), "deep")
joint = (rad <= R + 2) & ~stone
put(joint, "void")
Image.fromarray(art).save(DIR + "sigil_stone.png")

# Normals from a height field: the rim's bevel, the grooves' walls and a little of the stone's tone.
h = np.where(groove, -2.2, 0.0) + np.where(crack, -.7, 0.0) + tone * 1.0
h = np.where(stone, h - 1.4 * np.clip(rad - (edge - 3), 0, 3) / 3 * 1.5, -3.5)
gy, gx = np.gradient(h)
n = np.dstack([-gx, gy, np.full_like(h, 1.5)])
n /= np.linalg.norm(n, axis=2, keepdims=True)
Image.fromarray(((n * .5 + .5) * 255).round().astype(np.uint8)).save(DIR + "sigil_stone_n.png")

# When the light reaches each groove pixel: shortest way along the grooves from the ring's foot. A jump over
# bare stone (to a rune) costs more the wider it is.
eye = groove & (np.hypot((xx - c) / 19, (yy - c + 5) / 15) < 1)
def run(cells, starts):
    dist, heap = {}, [(d, p) for p, d in starts.items()]
    heapq.heapify(heap)
    while heap:
        d, (x, y) = heapq.heappop(heap)
        if (x, y) in dist: continue
        dist[x, y] = d
        for dx in range(-1, 2):
            for dy in range(-1, 2):
                q = (x + dx, y + dy)
                if q in cells and q not in dist: heapq.heappush(heap, (d + math.hypot(dx, dy), q))
    return dist
def cells_of(m): return {(int(x), int(y)) for y, x in zip(*np.nonzero(m))}
foot = max(cells_of(groove), key=lambda p: (p[1], -abs(p[0] - c)))
for x, y in run(cells_of(groove), {foot: 0.0}): eye[y, x] = False
left = cells_of(groove & ~eye)
arrive = run(left, {foot: 0.0})
while left - arrive.keys():
    rest = left - arrive.keys()
    gap, p, d = min(((math.dist(p, q), p, d) for p in rest for q, d in arrive.items() if abs(p[0] - q[0]) < 16 and abs(p[1] - q[1]) < 16),
                    key=lambda t: t[2] + 3 * t[0])
    arrive.update(run(rest, {p: d + 3 * gap}))
top = max(arrive.values())
arrive = {p: d / top * EYE_FROM for p, d in arrive.items()}
ey = cells_of(eye)
ex = [p[0] for p in ey]
half = max(c - min(ex), max(ex) - c)
arrive.update({p: EYE_FROM + (1 - EYE_FROM) * (1 - math.hypot(p[0] - c, (p[1] - c + 5)) / half * .95) for p in ey})

pts = np.array(list(arrive)); val = np.array(list(arrive.values()))
flow = np.zeros((N, N, 3), np.uint8)
for y in range(N):
    d = np.hypot(pts[:, 0][None, :] - np.arange(N)[:, None], pts[:, 1][None, :] - y)
    k = d.argmin(1)
    flow[y, :, 0] = np.clip(val[k] * 255, 0, 255).round()
    flow[y, :, 2] = np.clip(d.min(1) / REACH * 255, 0, 255).round()
flow[:, :, 1] = groove * 255
Image.fromarray(flow).save(DIR + "sigil_flow.png")

used = {tuple(p[:3]) for p in art.reshape(-1, 4) if p[3]}
assert used <= set(P.values()), used - set(P.values())
print("palette ok", len(used), "colours; grooves", int(groove.sum()), "eye", len(ey), "foot", foot)
