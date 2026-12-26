"""Paint the Capital's surfaces: a strip of 64 x 64 tiles, 2 pixels to a metre, in the scenery's summer ramps.

    python tools/art/vista/draw_capital.py

The city is seen from about a kilometre, where one screen pixel is 0.7 m, so every mark is broad. v = 0 is the top of a
wall or the crest of a roof.
"""
import random
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parent
PAL = Image.open(HERE.parent / "scenery" / "palette_summer.png").convert("RGB")
LEAF, NEEDLE, BARK, STONE, GRASS, BLUE, FLAME, MOSS, WOOD = range(9)
N = 64
LAYERS = ["low_wall", "low_roof", "mid_wall", "mid_roof", "high_wall", "high_roof", "rampart", "iron", "brick", "street", "garden", "palace"]


def c(row, step):
    return PAL.getpixel((max(0, min(7, step)), row))


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def tile(base):
    return [[base for _ in range(N)] for _ in range(N)]


def rect(t, x, y, w, h, col):
    for j in range(y, y + h):
        for i in range(x, x + w):
            t[j % N][i % N] = col


def patches(t, rnd, cols, count, w, h):
    for _ in range(count):
        rect(t, rnd.randrange(N), rnd.randrange(N), rnd.randint(*w), rnd.randint(*h), rnd.choice(cols))


def low_wall(r):
    """Sooty plaster and timber; a few lanterns burn at midday."""
    t = tile(mix(c(BARK, 4), c(WOOD, 3), .5))
    patches(t, r, [mix(c(BARK, 5), c(WOOD, 4), .4), c(BARK, 3)], 22, (6, 16), (4, 10))
    for y in range(0, N, 8):
        rect(t, 0, y, N, 1, c(BARK, 1))
    for x in range(0, N, 8):
        rect(t, x, 0, 1, N, c(BARK, 2))
    for y in range(3, N, 8):
        for x in range(3, N, 8):
            if r.random() < .62:
                rect(t, x, y, 3, 3, c(FLAME, 5) if r.random() < .22 else c(BARK, 0))
    return t


def shingles(r, cols, course, lit):
    t = tile(cols[1])
    for y in range(0, N, course):
        x = 0
        while x < N:
            w = r.randint(4, 9)
            rect(t, x, y, w, course, r.choice(cols))
            x += w
        rect(t, 0, y + course - 1, N, 1, cols[0])
    rect(t, 0, 0, N, 2, lit)
    return t


def low_roof(r):
    dark = [mix(c(BARK, 0), c(WOOD, 0), .5), mix(c(BARK, 1), c(WOOD, 1), .6), mix(c(BARK, 2), c(FLAME, 0), .3), mix(c(BARK, 1), c(NEEDLE, 1), .5)]
    return shingles(r, dark, 5, c(BARK, 3))


def windows(t, x0, y0, dx, dy, w, h, col, sill):
    for y in range(y0, N, dy):
        for x in range(x0, N, dx):
            rect(t, x, y, w, h, col)
            rect(t, x, y + h, w, 1, sill)


def mid_wall(r):
    base = mix(c(STONE, 6), c(FLAME, 7), .22)
    t = tile(base)
    patches(t, r, [mix(base, c(STONE, 5), .5), mix(base, c(STONE, 7), .6)], 16, (8, 18), (4, 8))
    windows(t, 2, 3, 8, 10, 3, 5, c(NEEDLE, 1), c(STONE, 7))
    for y in range(0, N, 10):
        rect(t, 0, y, N, 1, c(STONE, 4))
    return t


def mid_roof(r):
    slate = [mix(c(BLUE, 0), c(STONE, 1), .45), mix(c(BLUE, 1), c(STONE, 2), .5), mix(c(BLUE, 1), c(STONE, 3), .5), mix(c(BLUE, 0), c(STONE, 2), .4)]
    return shingles(r, slate, 6, mix(c(BLUE, 2), c(STONE, 5), .6))


def high_wall(r):
    base = mix(c(FLAME, 7), c(STONE, 7), .45)
    t = tile(base)
    patches(t, r, [mix(base, (255, 250, 235), .4), mix(base, c(STONE, 6), .35)], 12, (8, 18), (4, 10))
    windows(t, 2, 4, 8, 12, 2, 6, c(BLUE, 1), c(FLAME, 5))
    rect(t, 0, 0, N, 2, c(FLAME, 5))
    return t


def high_roof(r):
    gold = [mix(c(WOOD, 4), c(FLAME, 4), .5), mix(c(WOOD, 5), c(FLAME, 5), .6), mix(c(WOOD, 6), c(FLAME, 6), .5), mix(c(WOOD, 5), c(FLAME, 5), .45)]
    return shingles(r, gold, 6, c(FLAME, 7))


def rampart(r):
    base = mix(c(STONE, 5), c(FLAME, 7), .1)
    t = tile(base)
    for row, y in enumerate(range(0, N, 8)):
        x = (row % 2) * 6
        for _ in range(6):
            w = r.randint(8, 13)
            rect(t, x, y, w, 8, r.choice([base, mix(base, c(STONE, 6), .55), mix(base, c(STONE, 4), .5)]))
            rect(t, x, y, 1, 8, mix(base, c(STONE, 3), .55))
            x += w
        rect(t, 0, y, N, 1, mix(base, c(STONE, 3), .6))
    for x in range(8, N, 21):
        rect(t, x, 14, 2, 7, c(STONE, 0))
    return t


def iron(r):
    base = mix(c(NEEDLE, 0), c(BARK, 0), .6)
    t = tile(base)
    for x in range(0, N, 6):
        rect(t, x, 0, 1, N, mix(base, c(STONE, 2), .55))
    for y in range(0, N, 9):
        rect(t, 0, y, N, 2, mix(base, c(STONE, 1), .7))
    patches(t, r, [mix(base, c(FLAME, 0), .4)], 14, (2, 4), (3, 8))
    return t


def brick(r):
    base = mix(c(FLAME, 0), c(BARK, 3), .5)
    t = tile(base)
    patches(t, r, [mix(base, c(FLAME, 1), .4), c(BARK, 2)], 40, (3, 6), (2, 3))
    for y in range(0, N, 12):
        rect(t, 0, y, N, 2, c(BARK, 1))
    return t


def street(r):
    base = mix(c(BARK, 2), c(STONE, 1), .4)
    t = tile(base)
    patches(t, r, [mix(base, c(BARK, 3), .6), c(BARK, 1)], 40, (4, 12), (2, 5))
    return t


def garden(r):
    t = tile(c(LEAF, 4))
    patches(t, r, [c(LEAF, 5), c(LEAF, 3), c(GRASS, 5), c(LEAF, 6)], 60, (3, 7), (3, 6))
    return t


def palace(r):
    base = mix(c(FLAME, 7), (250, 247, 238), .7)
    t = tile(base)
    patches(t, r, [mix(base, c(STONE, 7), .35)], 10, (8, 16), (6, 12))
    for x in range(0, N, 16):
        rect(t, x, 0, 2, N, mix(base, c(STONE, 6), .5))
        for y in range(5, N, 22):
            rect(t, x + 7, y, 4, 12, c(BLUE, 1))
            rect(t, x + 7, y, 4, 1, c(FLAME, 5))
    for y in range(0, N, 22):
        rect(t, 0, y, N, 2, c(FLAME, 5))
    return t


strip = Image.new("RGB", (N, N * len(LAYERS)))
for k, name in enumerate(LAYERS):
    t = globals()[name](random.Random(40 + k))
    for y in range(N):
        for x in range(N):
            strip.putpixel((x, k * N + y), t[y][x])
strip.save(HERE / "capital_tiles.png")
wide = Image.new("RGB", (6 * 200, 2 * 200))
for k in range(len(LAYERS)):
    wide.paste(strip.crop((0, k * N, N, k * N + N)).resize((192, 192), 0), (k % 6 * 200, k // 6 * 200))
wide.save(HERE / "capital_tiles_view.png")
