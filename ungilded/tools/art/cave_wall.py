"""Draw the natural rock face of the cave walls: 8 x 3 metres at the terrain walls' 48 pixels to the metre, tiling both ways.

Tall broken planes, each lit by its own slope from the upper left, with dark clefts at some of their edges only, so that no
joint runs on into a course. PALETTE holds the colours of cave/rock_side and one darker, for the clefts. Run from anywhere, then a Godot
--import pass:

    python tools/art/cave_wall.py
"""
import pathlib

import numpy as np
from PIL import Image

OUT = pathlib.Path(__file__).resolve().parents[2] / "assets/textures/terrain/cave"
W, H = 384, 144
DRAPE = 24  # The wall shader draws the top half metre from the top texture and starts the body texture under it.
PALETTE = ["2a2624", "322f2c", "3c3731", "474038", "4d463d", "574f45", "645c52", "73695e"]
BIG, SMALL = 58, 330
SEED = 4


def noise(rng, across, down):
    """Smooth noise from -1 to 1 that tiles, with so many bumps across and down."""
    grid = rng.uniform(-1, 1, (down, across))
    y, x = np.mgrid[0:H, 0:W]
    u, v = x / W * across, y / H * down
    i, j = u.astype(int), v.astype(int)
    f, g = u - i, v - j
    f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)
    at = lambda a, b: grid[b % down, a % across]
    return (at(i, j) * (1 - f) + at(i + 1, j) * f) * (1 - g) + (at(i, j + 1) * (1 - f) + at(i + 1, j + 1) * f) * g


def planes(rng, count, stretch, bend):
    """Which plane each pixel lies on, the next nearest one, and how far the edge between them is."""
    y, x = np.mgrid[0:H, 0:W].astype(float)
    x, y = x + bend * noise(rng, 14, 5) + bend * .5 * noise(rng, 34, 13), y + bend * noise(rng, 12, 5) + bend * .5 * noise(rng, 38, 11)
    seeds = rng.uniform(0, 1, (count, 2)) * (W, H)
    dx = np.abs(x[..., None] - seeds[:, 0]) % W
    dy = np.abs(y[..., None] - seeds[:, 1]) % H
    dx, dy = np.minimum(dx, W - dx), np.minimum(dy, H - dy) / stretch
    far = np.hypot(dx, dy)
    order = np.argsort(far, axis=-1)[..., :2]
    near = np.take_along_axis(far, order, -1)
    gap = near[..., 1] - near[..., 0]
    # In pixels, however much the bend stretches it here.
    slope = np.hypot(np.roll(gap, -1, 1) - np.roll(gap, 1, 1), np.roll(gap, -1, 0) - np.roll(gap, 1, 0)) / 2
    return order[..., 0], order[..., 1], gap / np.maximum(slope, .5)


def face():
    rng = np.random.default_rng(SEED)
    big, beside, edge = planes(rng, BIG, 2.1, 7)
    small, _, chip = planes(rng, SMALL, 1.5, 5)
    light = rng.uniform(-1, 1, BIG)[big] * .6 + rng.uniform(-1, 1, SMALL)[small] * .6
    light += .35 * noise(rng, 10, 4) + .25 * noise(rng, 80, 30)
    # Every plane falls into shade toward its foot.
    drop = np.roll(big, 5, 0) != big
    light += .8 * (drop & (rng.uniform(0, 1, BIG)[big] > .35))
    light -= .5 * (np.roll(big, -4, 0) != big)
    # A cleft opens at some of the edges, and narrows and widens on its way.
    pair = np.random.default_rng(3).uniform(0, 1, (BIG, BIG))
    deep = np.maximum(pair, pair.T)[big, beside]
    width = np.clip((deep - .66) * 9, 0, 1.7) * (1 + .7 * noise(rng, 28, 10))
    light = np.where(edge < width * 1.9, light - .8, light)
    light = np.where(edge < width, -9, light)
    crack = (chip < .9) & (noise(rng, 22, 8) > .3)
    light = np.where(crack, light - .8, light)
    tone = np.where(light < -5, 0, np.clip(np.round(4.4 + light * 1.7), 1, len(PALETTE) - 1)).astype(int)
    return calm(tone)


def calm(tone):
    """Give a pixel that matches none of its neighbours the middle tone round it."""
    for _ in range(2):
        round_ = np.stack([np.roll(tone, s, a) for s, a in ((1, 0), (-1, 0), (1, 1), (-1, 1))])
        tone = np.where((round_ == tone).sum(0) < 1, np.sort(round_, 0)[1], tone)
    return tone


def lip(tone):
    """The ragged edge where the face meets the dark rock above."""
    rng = np.random.default_rng(5)
    deep = 3 + 3.5 * noise(rng, 26, 1)[0] + 2 * noise(rng, 82, 1)[0]
    y = np.arange(H)[:, None]
    return np.where(y < deep, 1, np.where(y < deep + 1.5, np.minimum(tone + 2, len(PALETTE) - 1), tone))


def save(tone, name):
    colours = np.array([[int(c[i:i + 2], 16) for i in (0, 2, 4)] for c in PALETTE], np.uint8)
    Image.fromarray(colours[tone]).save(OUT / name)


if __name__ == "__main__":
    rock = face()
    save(lip(rock), "rock_face_top.png")
    save(np.roll(rock, -DRAPE, 0), "rock_face.png")
