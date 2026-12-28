"""Paint the glass, cloth and lamplight of the lower ward's windows, 64 pixels to a metre.

    python tools/art/lower_ward/windows/draw_windows.py

unlit.png is laid over the old crooked panes in the timber and the stone atlas (put_windows.gd), so an unlit window takes the street's light
in its house's own material. lit.png is a texture of its own, unshaded. Every colour is in RAMPS. Also writes regions.json.
"""
import json
import math
import random
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parent
RAMPS = {
    "lead": "0b0c10 14161b",
    "glass": "10141c 171c26 1f2631 2a3340 3a4452",
    "soot": "111215 1a1c1f 24272b 30343a 41464c",
    "cloth": "2b2a2b 3a3837 4a4744 5a5650 69645b",
    "blue": "1a2130 28334a 3a4963", "red": "2a1d22 432b32 5c3b42", "green": "1f2a25 2f4038 43574c", "amber": "2f281d 493d2a 63543a", "pale": "2a323c 414c58 5b6772",
    # Lamplight, from dark to bright.
    "ember": "1b1618 2c1e1d 432a26 5d3a30 784f3c",
    "tallow": "2b2a29 4b463d 6e6652 91866a b3a784",
    "grey": "23262d 34373e 494b50 5d5e60 74726f",
    "corner": "151922 20242d 3c3a37 736a55 b8aa86",
    "hole": "07080b 0d0f14",
}
RAMPS = {k: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in v.split()] for k, v in RAMPS.items()}
REGIONS = {}


def noise(seed, cell, seedless=0):
    r = random.Random(str(seed))
    grid = [[r.random() for _ in range(32)] for _ in range(32)]

    def f(x, y):
        x, y = x / cell, y / cell
        i, j = math.floor(x), math.floor(y)
        u, v = x - i, y - j
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        g = lambda a, b: grid[b % 32][a % 32]
        return (g(i, j) * (1 - u) + g(i + 1, j) * u) * (1 - v) + (g(i, j + 1) * (1 - u) + g(i + 1, j + 1) * u) * v
    return f


def some(*key):
    return random.Random(str(key)).random()


# A pattern gives, for a pixel: None on lead, or the pane it lies in and how much lighter the pixel is than its pane.
def lattice(x, y):
    a, b = 7 * x + 5 * y, 7 * x - 5 * y
    if a % 70 < 7 or b % 70 < 7: return None
    return (a // 70, b // 70), 0.5 if a % 70 < 14 else 0


def crown(x, y):
    i, j = x // 13, y // 13
    dx, dy = x % 13 - 6, y % 13 - 6
    r = math.hypot(dx, dy)
    if dx == 6 or dy == 6: return None
    if r > 6.2: return (i, j, "gap"), -1.6
    if r > 5.0: return (i, j), 0.9 if dx + dy < 0 else -0.6
    if r < 1.5: return (i, j), 1.4 if dx + dy <= 0 else -0.8
    return (i, j), 0.35 if 2.6 < r < 3.7 else 0


def plain(x, y):
    # A slanting gleam in some panes, as in glass that is not quite flat.
    return (x // 20, y // 18), 0.7 if (x + y * 2) % 47 < 6 else 0


def cloth(x, y):
    # Folds that hang from the top corners, a seam, and a sewn patch.
    fold = math.sin(x * 0.42 + math.sin(y * 0.09) * 2.2) * 0.55
    if 27 <= x < 38 and 40 <= y < 53:
        edge = x in (27, 37) or y in (40, 52)
        return "patch", (-1.5 if (x + y) % 3 else 0.8) if edge else 0.7 + fold * 0.4
    if x == 16 and y % 4 < 2: return "sheet", -1.3
    return "sheet", fold


PATTERNS = {"lattice": lattice, "crown": crown, "plain": plain, "soot": plain, "cloth": cloth}


def shade(ramp, level, img, at):
    c = RAMPS[ramp]
    img.putpixel(at, c[max(0, min(len(c) - 1, math.floor(level)))] + (255,))


def unlit():
    """256 x 82, the place of the old panes from x 192, y 320. Nothing goes outside the areas that only the old panes used."""
    img = Image.new("RGBA", (256, 82), (0, 0, 0, 0))

    def tile(name, x0, y0, w, h, f):
        REGIONS[name] = [192 + x0, 320 + y0, w, h]
        for y in range(h):
            for x in range(w): f(x, y, (x0 + x, y0 + y))

    def pane(name, ramp, base, dirt, seed):
        n, m = noise(seed, 9), noise(seed + "b", 4)

        def f(x, y, at):
            got = PATTERNS[name](x, y)
            if got is None: return shade("lead", 1 if some(seed, x // 3, y // 3) > 0.8 else 0, img, at)
            who, more = got
            # The top of a pane shows the sky a little. Soot and damp lie in blots.
            level = base + more + some(seed, who) * 1.5 - (n(x, y) > 0.62) * dirt + (m(x, y) > 0.8) * 0.5
            shade(ramp, level, img, at)
        return f
    tile("cloth_dark", 0, 0, 46, 80, pane("cloth", "cloth", 1.3, 0.8, "c"))
    tile("lattice_dark", 48, 0, 40, 42, pane("lattice", "glass", 0.8, 1.0, "l"))
    tile("crown_dark", 88, 0, 39, 52, pane("crown", "glass", 1.3, 0.8, "o"))
    tile("plain_dark", 128, 0, 40, 52, pane("plain", "glass", 0.8, 1.0, "p"))
    tile("soot_dark", 168, 0, 40, 52, pane("soot", "soot", 1.2, 1.2, "s"))
    church(tile, img)
    # Pieces of glass left in a frame, over the dark of the room.
    teeth = [some("tooth", i) for i in range(12)]

    def broken(x, y, at):
        cut = 4 + 9 * teeth[x // 6] - abs(x % 6 - 3) * 1.6
        if y > 19 - cut * 0.7 or y < cut * 0.45 or x < 4 - y % 5: return shade("glass", 1.2 + some("b", x // 5) * 1.4, img, at)
        shade("hole", 0, img, at)
    tile("broken_dark", 48, 52, 40, 20, broken)
    tile("hole", 88, 53, 16, 16, lambda x, y, at: shade("hole", 0, img, at))
    img.save(HERE / "unlit.png")


def church(tile, img):
    """The chapel's old glass: a border of short panes and diamonds inside, dull with dirt. Some are out and some stopped with board."""
    lost, n = {(1, 0), (2, -1), (3, 0), (2, 1)}, noise("church", 7)

    def f(x, y, at):
        if x in (6, 41) or y in (6, 45) or (x < 6 or x > 41) and y % 13 == 0 or (y < 6 or y > 45) and x % 12 == 0: return shade("lead", 0, img, at)
        if x < 6 or x > 41 or y < 6 or y > 45: who = ("edge", x // 12, y // 13)
        else:
            a, b = 5 * (x - 6) + 4 * (y - 6), 5 * (x - 6) - 4 * (y - 6)
            if a % 60 < 6 or b % 60 < 6: return shade("lead", 0, img, at)
            who = (a // 60, b // 60)
        if who in lost: return shade("hole", 0, img, at)
        shade(("blue", "red", "green", "amber", "pale")[int(some("ch", who) * 5)], 0.4 + 2.2 * n(x, y) - 0.6 * (y / 52) + some(who) * 0.6, img, at)
    tile("church_dark", 208, 0, 48, 52, f)


def lit():
    """Five patterns in four kinds of lamplight, three of each, 48 x 80. And a strip for the light between boards."""
    img = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    i = 0
    for name in PATTERNS:
        for tone in ("ember", "tallow", "grey", "corner"):
            for v in range(3):
                x0, y0 = i % 10 * 50, i // 10 * 82
                i += 1
                region = f"lit_{name}_{tone}_{v}"
                REGIONS[region] = [x0, y0, 48, 80]
                n, m = noise(region, 10), noise(region + "b", 5)
                # Where the lamp stands. Its light falls off over the sheet in steps.
                lamp = [(9, 66), (38, 60), (13, 26)][v] if tone == "corner" else [(24, 44), (31, 54), (16, 34)][v]
                for y in range(80):
                    for x in range(48):
                        at = (x0 + x, y0 + y)
                        got = PATTERNS[name](x, y)
                        far = math.hypot(x - lamp[0], (y - lamp[1]) * 0.8)
                        if tone == "corner": level = 4.9 - far / 8.5
                        elif name == "cloth": level = 3.9 - far / 17
                        else: level = 4.1 - far / 24
                        if got is None:
                            shade("lead", 1 if tone in ("tallow", "corner") and level > 2.5 else 0, img, at)
                            continue
                        who, more = got
                        level += more * 0.6 + (some(region, who) - 0.5) * (0.5 if name == "cloth" else 1.3) + (n(x, y) - 0.5) * 1.1
                        # Dirt lies thick at the foot and in the corners.
                        level -= max(0, y - 66) * 0.09 + (m(x, y) > 0.72) * (1.5 if name == "soot" else 0.6)
                        if name == "soot": level -= 0.5
                        shade(tone, level, img, at)
    for j, tone in enumerate(("ember", "tallow", "grey", "corner")):
        REGIONS[f"gap_{tone}"] = [j * 20, 496, 16, 16]
        for y in range(16):
            for x in range(16): shade(tone, 3 + (some("gap", y // 5) > 0.5), img, (j * 20 + x, 496 + y))
    img.save(HERE / "lit.png")


unlit()
lit()
(HERE / "regions.json").write_text(json.dumps(REGIONS))
