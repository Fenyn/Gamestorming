"""Draws the side faces of natural ground in the swamp and desert rooms: 48 x 48 pixels to the metre, in fixed palettes.

    python tools/art/draw_banks.py [out folder]

The wall shader shows the first half metre of <name>_top.png under the lip and repeats <name>.png below it, so the top is
the body moved up by half a tile with the ground hanging over it."""
import math, pathlib, random, sys
from PIL import Image

N = 48
OUT = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else pathlib.Path(__file__).parents[2] / "assets/textures/terrain"
EARTH = ["1f1910", "2d2416", "3d311d", "4e3f26", "625131", "786542"]
ROOT = ["1f1910", "54442c", "786343", "98835d"]
STONE = ["3a3d33", "555a4b", "717764"]
MOSS = ["2a331d", "3e4d28", "546632", "6c7f42"]
ROCK = ["4a3420", "644829", "7d5d37", "967247", "b08a5a", "c9a673"]


class Face:
    def __init__(self, fill): self.px = [[fill] * N for _ in range(N)]
    def put(self, x, y, c, wrap=True):
        if wrap or 0 <= y < N: self.px[y % N][x % N] = c
    def get(self, x, y): return self.px[y % N][x % N]

    def raised(self):
        """The same face half a tile up, for the metre under the lip."""
        up = Face(""); up.px = [row[:] for row in self.px[N // 2:] + self.px[:N // 2]]
        return up

    def save(self, name, palette):
        used = {c for row in self.px for c in row}
        assert used <= set(palette), used - set(palette)
        im = Image.new("RGB", (N, N))
        for y, row in enumerate(self.px):
            for x, c in enumerate(row): im.putpixel((x, y), tuple(bytes.fromhex(c)))
        (OUT / name).parent.mkdir(parents=True, exist_ok=True); im.save(OUT / name)


def clod(face, rng, cx, cy, rx, ry, ramp):
    """A lump of earth: lit along its top, dark under it."""
    wob = [rng.uniform(.78, 1.15) for _ in range(8)]
    def inside(x, y):
        a = (math.atan2(y / ry, x / rx) / math.tau % 1) * 8; i = int(a); r = wob[i % 8] * (1 - a % 1) + wob[(i + 1) % 8] * (a % 1)
        return (x / rx) ** 2 + (y / ry) ** 2 <= r * r
    for y in range(-ry - 2, ry + 4):
        for x in range(-rx - 2, rx + 3):
            if not inside(x, y):
                if inside(x, y - 1): face.put(cx + x, cy + y, ramp[0])
                continue
            top, foot = not inside(x, y - 1), not inside(x, y + 1)
            face.put(cx + x, cy + y, ramp[3] if top else ramp[1] if foot or not inside(x + 1, y) else ramp[2])


def root(face, rng, x, y, long, wide, lean=0.0):
    """A root that hangs down the face, thinner toward its tip, with side roots."""
    at = float(x)
    for i in range(long):
        w = max(1, round(wide * (1 - i / long) + .3))
        px, py = round(at), y + i
        for k in range(w): face.put(px + k, py, ROOT[3] if k == 0 and w > 1 else ROOT[2] if k < w - 1 or w == 1 else ROOT[1])
        face.put(px + w, py, ROOT[0])
        lean += rng.uniform(-.28, .28); lean = max(-.8, min(.8, lean)); at += lean
        if wide > 1 and i > 4 and rng.random() < .11: root(face, rng, px, py, rng.randint(5, 11), 1, rng.choice((-.7, .7)))


def earth():
    rng = random.Random(11); face = Face(EARTH[1])
    for _ in range(95):
        shade = rng.choice((0, 0, 1, 1, 1, 2)); clod(face, rng, rng.randrange(N), rng.randrange(N), rng.randint(3, 7), rng.randint(2, 4), EARTH[shade:shade + 4])
    for _ in range(5): clod(face, rng, rng.randrange(N), rng.randrange(N), rng.randint(2, 3), rng.randint(1, 2), [EARTH[0], *STONE])
    for x, y, long, wide, lean in ((5, 20, 40, 3, .2), (19, 26, 25, 2, -.3), (31, 23, 44, 3, -.2), (42, 27, 22, 2, .3), (13, 4, 14, 1, .1)): root(face, rng, x, y, long, wide, lean)
    return face


def turf(face, rng, deepest):
    """Grass and moss over the lip, in tufts of uneven length."""
    long = 3.0
    for x in range(N):
        long = max(2, min(deepest, long + rng.choice((-2, -1, 0, 0, 1, 2))))
        if x > N - 5: long = min(long, 3 + (N - x))
        for y in range(int(long) + 1):
            left = int(long) - y
            face.put(x, y, MOSS[0] if left == 0 else MOSS[3] if y == 0 else MOSS[1 if left < 2 or rng.random() < .3 else 2], wrap=False)


def crust(face, rng):
    """Wet earth over the lip."""
    for x in range(N):
        deep = 2 + (rng.random() < .4)
        for y in range(deep + 1): face.put(x, y, EARTH[5] if y == 0 else EARTH[0] if y == deep else EARTH[4 if rng.random() < .7 else 3], wrap=False)


def layers():
    """Sandstone: beds of uneven height, worn back at their joints, with a few cracks."""
    rng = random.Random(5); face = Face(ROCK[2]); y = 0
    wave = lambda x, k, p: round(1.1 * math.sin(math.tau * x / N * k + p) + .7 * math.sin(math.tau * x / N * (k + 2) + p * 2))
    beds = [7, 4, 9, 5, 3, 8, 5, 7]
    for i, high in enumerate(beds):
        body, p, k = (2, 3, 2, 3, 1, 3, 2, 2)[i], rng.uniform(0, 6), rng.choice((1, 2))
        q, j = (rng.uniform(0, 6), rng.choice((1, 2)))
        for x in range(N):
            for d in range(high + 3):
                face.put(x, y + d + wave(x, k, p), ROCK[min(5, body + 2)] if d == 0 else ROCK[body + 1] if d == 1 or rng.random() < .06 else ROCK[body])
        y += high
        for x in range(N):
            face.put(x, y - 1 + wave(x, j, q), ROCK[0 if (x * 7 + i * 13) % 11 > 2 else 1])
            if (x * 5 + i * 3) % 9 > 3: face.put(x, y - 2 + wave(x, j, q), ROCK[max(0, body - 1)])
    for _ in range(7):
        x, y0 = rng.randrange(N), rng.randrange(N)
        for d in range(rng.randint(4, 10)):
            face.put(x, y0 + d, ROCK[0]); face.put(x + 1, y0 + d, ROCK[4])
            x += rng.choice((-1, 0, 0, 1))
    return face


def sand(face, rng):
    for x in range(N):
        deep = 2 + round(1.2 + 1.2 * math.sin(math.tau * x / N * 3)) + (rng.random() < .3)
        for y in range(deep + 1): face.put(x, y, ROCK[5] if y < deep - 1 else ROCK[4] if y < deep else ROCK[1], wrap=False)


if __name__ == "__main__":
    body = earth(); swamp = EARTH + ROOT + STONE + MOSS
    body.save("swamp/bank_earth.png", swamp)
    top = body.raised(); turf(top, random.Random(3), 8); top.save("swamp/bank_earth_turf.png", swamp)
    top = body.raised(); crust(top, random.Random(4)); top.save("swamp/bank_earth_top.png", swamp)
    body = layers(); body.save("desert/bank_rock.png", ROCK)
    top = body.raised(); sand(top, random.Random(6)); top.save("desert/bank_rock_top.png", ROCK)
