"""The wet patch under a sewer outlet: a dark soak that thins out over the stones, with moss where it stays damp. 72 x 72.

python tools/art/room_life/draw_pipe_wet.py
"""
import math
from pathlib import Path

from PIL import Image

HEX = ["00000000", "121a18", "1a2622", "24332c", "2e3a22", "44522c", "5d6a38"]
OUT = Path(__file__).parents[3] / "assets/models/scenery/sewer/pipe_wet.png"
SIZE = 72


def noise(x, y, cell, seed):
    def at(i, j):
        v = math.sin(i * 127.1 + j * 311.7 + seed * 74.7) * 43758.5453
        return v - math.floor(v)
    i, j, u, v = x // cell, y // cell, x % cell / cell, y % cell / cell
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    return (at(i, j) * (1 - u) + at(i + 1, j) * u) * (1 - v) + (at(i, j + 1) * (1 - u) + at(i + 1, j + 1) * u) * v


def index(x, y):
    r = math.hypot(x - 35.5, y - 35.5) / 35
    v = 0.62 - r + (noise(x, y, 14, 1) - 0.5) * 0.9 + (noise(x, y, 5, 2) - 0.5) * 0.55
    if v < 0.06 or r > 0.98 or (v < 0.2 and noise(x, y, 2, 3) > 0.55):
        return 0
    if v < 0.34 and noise(x, y, 6, 4) > 0.56:
        return 4 + int(noise(x, y, 2, 5) * 2.99)
    return 1 if v > 0.55 else 2 if v > 0.25 else 3


colours = [tuple(bytes.fromhex(h if len(h) == 8 else h + "ff")) for h in HEX]
image = Image.new("RGBA", (SIZE, SIZE))
image.putdata([colours[index(x, y)] for y in range(SIZE) for x in range(SIZE)])
assert {c for _, c in image.getcolors()} <= set(colours)
image.save(OUT)
