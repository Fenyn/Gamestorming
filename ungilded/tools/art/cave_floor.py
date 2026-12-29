"""Draw the natural rock ground of the caves, 8 x 8 metres at the ground's 64 pixels to the metre, tiling both ways:
rock_ground is the worn floor the party walks on, rock_top the rougher, darker rock above the walls.

Low worn shelves, each lit along its upper left edge and dark along the other, with a few cracks that start and stop. No crack closes
a ring, since closed rings read as laid stones. The colours are those of the wall (cave_wall.py), darker for rock_top.
Run from anywhere, then a Godot --import pass:

    python tools/art/cave_floor.py
"""
import pathlib

import numpy as np
from PIL import Image

OUT = pathlib.Path(__file__).resolve().parents[2] / "assets/textures/terrain/cave"
SIZE = 512
GROUND = ["322f2c", "3c3731", "474038", "4d463d", "574f45", "5e564b", "645c52", "73695e"]
TOP = ["1c1a19", "24211f", "2a2624", "322f2c", "37332e", "3c3731", "474038", "4d463d"]


def noise(rng, bumps, x=None, y=None):
    """Smooth noise from about -1 to 1 that tiles, with so many bumps along a side."""
    if x is None:
        y, x = np.mgrid[0:SIZE, 0:SIZE].astype(float)
    turn = rng.uniform(0, 2 * np.pi, (bumps, bumps))
    u, v = x / SIZE * bumps, y / SIZE * bumps
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    f, g = u - i, v - j
    def corner(a, b):
        t = turn[(j + b) % bumps, (i + a) % bumps]
        return np.cos(t) * (f - a) + np.sin(t) * (g - b)
    s, t = f ** 3 * (f * (6 * f - 15) + 10), g ** 3 * (g * (6 * g - 15) + 10)
    return 1.6 * ((corner(0, 0) * (1 - s) + corner(1, 0) * s) * (1 - t) + (corner(0, 1) * (1 - s) + corner(1, 1) * s) * t)


def planes(rng, count, x, y):
    """The tone of the broad flat plane each pixel lies on, leaning a little to one side."""
    seeds, tone, lean = rng.uniform(0, SIZE, (count, 2)), rng.uniform(-1, 1, count), rng.uniform(-1, 1, (count, 2))
    near, light = np.full((SIZE, SIZE), np.inf), np.zeros((SIZE, SIZE))
    for (a, b), t, (p, q) in zip(seeds, tone, lean):
        dx, dy = (x - a + SIZE / 2) % SIZE - SIZE / 2, (y - b + SIZE / 2) % SIZE - SIZE / 2
        far = dx * dx + dy * dy
        light = np.where(far < near, t + (p * dx + q * dy) / 60, light)
        near = np.minimum(far, near)
    return light


def rock(seed, shelves, cracks, rough, facets):
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(float)
    x, y = x + 16 * noise(rng, 10) + 5 * noise(rng, 34), y + 16 * noise(rng, 10) + 5 * noise(rng, 34)
    height = noise(rng, 5, x, y) + .5 * noise(rng, 11, x, y)
    level = np.floor(height * shelves)
    light = .35 * noise(rng, 7) + facets * planes(rng, 60, x, y) + .5 * facets * planes(rng, 420, x, y) + .25 * noise(rng, 18, x, y) + rough * noise(rng, 64)
    # The step between two shelves: a lit lip on the side toward the light, a dark foot on the other. It fades out along its way.
    edge = noise(rng, 12) > -.1
    step = level - np.roll(level, (3, 3), (0, 1))
    light = np.where(edge & (step > 0), light + .9, np.where(edge & (step < 0), light - 1.3, light))
    # Cracks follow the zero line of a slow noise, only where a second noise lets them through.
    line = noise(rng, 6, x, y)
    slope = np.hypot(np.roll(line, -1, 1) - np.roll(line, 1, 1), np.roll(line, -1, 0) - np.roll(line, 1, 0)) / 2
    away = np.abs(line) / np.maximum(slope, .004)
    open_ = np.clip((noise(rng, 7) - cracks) * 6, 0, 1.4)
    light = np.where(away < open_ * 2, light - .7, light)
    light = np.where(away < open_, -9, light)
    # Loose chips, each a lit pixel or three over its shadow.
    for _ in range(int(260 * rough)):
        a, b, w = rng.integers(0, SIZE), rng.integers(0, SIZE), rng.integers(2, 5)
        cols = (b + np.arange(w)) % SIZE
        light[a, cols], light[(a + 1) % SIZE, cols], light[(a + 2) % SIZE, (cols + 1) % SIZE] = 1.7, .7, -1.8
    tone = np.where(light < -5, 0, np.clip(np.round(4 + light * 1.5), 1, 7)).astype(int)
    for _ in range(2):
        near = np.stack([np.roll(tone, s, a) for s, a in ((1, 0), (-1, 0), (1, 1), (-1, 1))])
        tone = np.where((near == tone).sum(0) < 1, np.sort(near, 0)[1], tone)
    return tone


def save(tone, palette, name):
    colours = np.array([[int(c[i:i + 2], 16) for i in (0, 2, 4)] for c in palette], np.uint8)
    Image.fromarray(colours[tone]).save(OUT / name)


if __name__ == "__main__":
    save(rock(seed=7, shelves=2.2, cracks=.12, rough=.3, facets=.5), GROUND, "rock_ground.png")
    save(rock(seed=11, shelves=4, cracks=-.05, rough=.45, facets=.75), TOP, "rock_top.png")
