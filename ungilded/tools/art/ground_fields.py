"""Draw or recolour ground that lies flat: lake ice, swamp earth and mud, and the soil over the root cellar.

64 pixels to the metre. Run from anywhere, then a Godot --import pass:

    python tools/art/ground_fields.py
"""
import numpy as np

from tiling import Sheet, calm, recolour, rgb, save

ICE = rgb(["4f86a3", "6a9fb8", "7fb0c6", "8ab9cc", "96c2d3", "a6cddb", "d3e8ee", "ecf6f8"])


def ice():
    """One frozen sheet: cloudy patches, long cracks that fork, and strings of bubbles."""
    s = Sheet(512, 512, 31)
    rng = s.rng
    at = s.bent(22, 6, 6)
    cloud = s.noise(4, 4, at) + .5 * s.noise(9, 9, at) + .25 * s.noise(22, 22, at)
    light = 2.7 + 1.35 * cloud
    light = np.where(cloud > .45, light + .5, light)
    tone = calm(np.clip(np.round(light), 1, 5).astype(int))
    # The streaks a skate or the wind leaves, all much the same way.
    for _ in range(26):
        x, y, long = rng.uniform(0, 512), rng.uniform(0, 512), rng.uniform(14, 60)
        for t in range(int(long)):
            a, b = int(y + t * .35) % 512, int(x + t) % 512
            tone[a, b] = min(tone[a, b] + 1, 6)
    for start, turn in ((60, .35), (330, .15), (200, 2.0), (420, 1.3), (120, 2.7)):
        crack(s, tone, start, start * 1.7 % 512, turn, rng.integers(26, 46), 2)
    for _ in range(90):
        x, y = rng.integers(0, 512, 2)
        if cloud[y, x] > .1:
            tone[y, x] = tone[y, (x + 1) % 512] = 6
    save(ICE[tone], "snow/ice_sheet.png")


def crack(s, tone, x, y, turn, steps, width):
    rng = s.rng
    points = [(x, y)]
    for i in range(steps):
        turn += rng.normal(0, .05) + (rng.choice((-.35, .35)) if rng.random() < .06 else 0)
        x, y = x + np.cos(turn) * 11, y + np.sin(turn) * 11
        points.append((x, y))
        if width > 1 and rng.random() < .16:
            crack(s, tone, x, y, turn + rng.choice((-1, 1)) * rng.uniform(.5, 1.1), rng.integers(4, 12), 1)
    if width > 1:
        # The crack goes down into the ice as a hazy sheet that leans to one side.
        lean = rng.uniform(3, 9)
        for d in np.arange(1, lean, .7):
            s.line([(a + d * (.4 + .6 * np.sin(n * .5 + lean) ** 2), b + d) for n, (a, b) in enumerate(points)], 1, 5 if d < lean * .5 else 4, tone)
    s.line(points, width, 7 if width > 1 else 6, tone)


BOARDS = rgb(["1f1510", "2b1d15", "38261b", "443022", "50392a", "5c4433"])


def boards():
    """The rough boards of a loft floor, seen from above: wide, laid end to end, with nails at the joints."""
    s = Sheet(512, 512, 41)
    rng = s.rng
    tone = np.zeros((512, 512), int)
    grain = s.noise(128, 6) + .7 * s.noise(64, 3)
    x = 0
    for wide in WIDTHS:
        y = start = rng.integers(0, 512)
        while y < start + 512:
            long = min(rng.integers(130, 260), start + 512 - y)
            if start + 512 - y - long < 60:
                long = start + 512 - y
            rows = np.arange(y, y + long) % 512
            base, bow = rng.uniform(2.1, 3.4), rng.uniform(-.5, .5)
            for c in range(wide):
                light = base + .8 * grain[rows, (x + c) % 512] + bow * (c / wide - .5)
                light = light - (c == wide - 1) * 5 - (c == 0) * -.9
                tone[rows, (x + c) % 512] = np.clip(np.round(light), 0, 5)
            tone[rows[-2:], x:x + wide] = 0
            for r in (rows[5], rows[-8]):
                for c in (4, wide - 6):
                    tone[r, x + c] = 0
                    tone[(r + 1) % 512, x + c] = 5
            y += long
        x += wide
    save(BOARDS[tone], "farm/loft_boards.png")


WIDTHS = [21, 17, 24, 19, 23, 18, 20, 26, 19, 22, 17, 24, 21, 18, 23, 20, 25, 19, 22, 18, 24, 21, 17, 34 - 0]
WIDTHS[-1] = 512 - sum(WIDTHS[:-1])

if __name__ == "__main__":
    ice()
    boards()
    recolour("gs/dirt_field.png", (170, 134, 90), 13, "desert/packed_road.png")
    recolour("cave/rock_top.png", (50, 52, 47), 7, "sewer/rock_top.png")
    recolour("cave/rock_top.png", (47, 49, 55), 6, "crypt/rock_top.png")
    recolour("cave/rock_top.png", (80, 60, 40), 9, "tomb/rock_top.png")
    recolour("gs/dirt_field.png", (66, 54, 37), 10, "swamp/wet_earth.png")
    recolour("gs/mud_field.png", (47, 41, 30), 8, "swamp/wet_mud.png")
    recolour("gs/dirt_field.png", (62, 48, 35), 8, "bank/soil_top.png")
