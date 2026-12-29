"""Pieces the drawn terrain textures share. Everything tiles both ways, and every colour comes from a palette, dark to light."""
import pathlib

import numpy as np
from PIL import Image

TERRAIN = pathlib.Path(__file__).resolve().parents[2] / "assets/textures/terrain"


class Sheet:
    """A tiling sheet of a size in pixels with its own random numbers."""

    def __init__(self, width, height, seed):
        self.width, self.height, self.rng = width, height, np.random.default_rng(seed)
        self.y, self.x = np.mgrid[0:height, 0:width].astype(float)

    def noise(self, across, down, at=None):
        """Smooth noise from about -1 to 1, with so many bumps across and down."""
        x, y = at or (self.x, self.y)
        turn = self.rng.uniform(0, 2 * np.pi, (down, across))
        u, v = x / self.width * across, y / self.height * down
        i, j = np.floor(u).astype(int), np.floor(v).astype(int)
        f, g = u - i, v - j

        def corner(a, b):
            t = turn[(j + b) % down, (i + a) % across]
            return np.cos(t) * (f - a) + np.sin(t) * (g - b)

        s, t = f ** 3 * (f * (6 * f - 15) + 10), g ** 3 * (g * (6 * g - 15) + 10)
        return 1.6 * ((corner(0, 0) * (1 - s) + corner(1, 0) * s) * (1 - t) + (corner(0, 1) * (1 - s) + corner(1, 1) * s) * t)

    def bent(self, by, across, down):
        """The sheet's places, pushed about by noise."""
        return self.x + by * self.noise(across, down), self.y + by * self.noise(across, down)

    def lit(self, height, by):
        """How far a bumpy surface faces the light at the upper left."""
        return by * (height - np.roll(height, (1, 1), (0, 1)))

    def line(self, points, width, value, onto):
        """Lay a soft-cornered line through points, the way a crack or a root runs."""
        for (x0, y0), (x1, y1) in zip(points, points[1:]):
            for t in np.linspace(0, 1, int(max(abs(x1 - x0), abs(y1 - y0))) + 1):
                x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
                for d in range(width):
                    onto[int(y) % self.height, int(x + d) % self.width] = value


def calm(tone):
    """Give a pixel that matches none of its neighbours the middle tone round it."""
    for _ in range(2):
        near = np.stack([np.roll(tone, s, a) for s, a in ((1, 0), (-1, 0), (1, 1), (-1, 1))])
        tone = np.where((near == tone).sum(0) < 1, np.sort(near, 0)[1], tone)
    return tone


def rgb(palette):
    return np.array([[int(c[i:i + 2], 16) for i in (0, 2, 4)] for c in palette], np.uint8)


def save(colours, name):
    out = TERRAIN / name
    out.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(colours.astype(np.uint8)).save(out)


def recolour(source, target, spread, name):
    """Another painting of ours in new colours: its light and dark pattern round one target colour."""
    grey = np.asarray(Image.open(TERRAIN / source).convert("L"), float)
    grey = (grey - grey.mean()) / grey.std()
    save(np.clip(np.array(target) + grey[..., None] * spread * np.array(target) / np.mean(target), 0, 255), name)
