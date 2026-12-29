"""Draw the sides of raised ground: the earth banks of forest and farm rooms and the ledges of the snow rooms.

8 x 3 metres at the terrain walls' 48 pixels to the metre. The wall shader draws the top half metre from the _top or _turf picture and
starts the body picture under it. Run from anywhere, then a Godot --import pass:

    python tools/art/ground_sides.py
"""
import numpy as np

from cave_wall import face
from tiling import Sheet, calm, rgb, save

W, H, DRAPE = 384, 144, 24
WOOD_EARTH = ["2e2118", "3d2c1f", "4b3726", "59422d", "674e36", "755b40", "846a4c"]
SWAMP_EARTH = ["1c1710", "272016", "33291b", "3f3322", "4b3e29", "574932", "64563c"]
STONE = rgb(["3a3630", "5a544a", "757064", "928b7c"])
ROOT = rgb(["33241a", "6b5239", "927450"])
# The greens of gs/grass_field.
WOOD_TURF = ["26401f", "315425", "3d652b", "497531", "578539"]
# The greens of swamp/grass_field.
SWAMP_TURF = ["2a3820", "354628", "43592f", "536b3a", "5f7a43"]
SLATE = rgb(["232a31", "2d353d", "38424b", "444f59", "515d67", "606d77", "718089", "85949c"])
SNOW = rgb(["8fa3b5", "aebfce", "c8d5df", "dde6ec"])


def earth():
    s = Sheet(W, H, 21)
    at = s.bent(5, 26, 10)
    lumps = s.noise(22, 9, at) + .6 * s.noise(48, 18, at)
    light = .45 * s.noise(7, 3) + s.lit(lumps, 2.4) + .3 * s.noise(96, 36)
    # Bands of darker and paler soil, broken off along their way.
    light += .4 * np.sin((s.y + 7 * s.noise(6, 2)) / H * 2 * np.pi * 3) * (s.noise(9, 3) > -.2)
    # Pits where a clod has dropped out.
    pits = s.noise(40, 16, at) < -.62
    light = np.where(pits, light - 1.3, light)
    # Under the grass the soil is dark with old roots, and pales a hand's width down.
    light -= 1.1 * np.clip(1.25 - (s.y + 4 * s.noise(20, 5)) / 26, 0, 1)
    picture = EARTH[calm(np.clip(np.round(3.2 + light * 1.5), 0, 6).astype(int))]
    roots(s, picture)
    stones(s, picture)
    return picture


def roots(s, picture):
    rng = s.rng
    for x in np.arange(12, W, 27) + rng.uniform(-10, 10, 14):
        y, lean, thick = rng.uniform(-4, 14), rng.uniform(-.6, .6), 2 if rng.random() < .4 else 1
        points = [(x, y)]
        for _ in range(rng.integers(4, 10)):
            lean = np.clip(lean + rng.uniform(-.6, .6), -1.3, 1.3)
            x, y = x + lean * 4, y + rng.uniform(2, 5)
            points.append((x, y))
        s.line([(a + thick, b + 1) for a, b in points], 1, ROOT[0], picture)
        s.line(points, thick, ROOT[1], picture)
        s.line(points[:len(points) // 2 + 1], 1, ROOT[2], picture)


def stones(s, picture):
    rng = s.rng
    for _ in range(46):
        cx, cy, a, b = rng.uniform(0, W), rng.uniform(4, H), rng.uniform(1.6, 5), rng.uniform(1.3, 3)
        dx, dy = (s.x - cx + W / 2) % W - W / 2, (s.y - cy + H / 2) % H - H / 2
        dx = dx + .3 * dy * rng.uniform(-1, 1)
        far, under = np.hypot(dx / a, dy / b), np.hypot(dx / a, (dy - 1.3) / b)
        picture[(under < 1.12) & (far >= 1)] = EARTH[0]
        tone = np.clip(np.round(1.9 - dy / b * 1.1 - dx / a * .5), 1, 3).astype(int)
        picture[far < 1] = STONE[tone][far < 1]


def hang(s, deep, picture, coat, shadow):
    """Lay a coat over the top edge, down to a depth for each column, with its shadow on the face under it."""
    for x in range(W):
        d = int(round(deep[x]))
        picture[d:d + 3, x] = shadow
        picture[:d, x] = coat[:d, x]


def turf(s):
    rng = s.rng
    deep = 7 + 4.5 * s.noise(17, 1)[0] + 2.5 * s.noise(45, 1)[0]
    blades = rng.uniform(0, 1, W)
    deep = np.where(blades > .8, deep + rng.uniform(2, 6, W), np.where(blades > .5, deep + 1.5, deep))
    light = .8 * s.noise(18, 8) + .5 * s.noise(90, 9) - .12 * (s.y - 5)
    return np.clip(deep, 3, 17), TURF[np.clip(np.round(2.4 + light * 1.4), 0, 4).astype(int)]


def drift(s, colours=None):
    colours = SNOW if colours is None else colours
    deep = 8 + 5 * s.noise(13, 1)[0] + 2 * s.noise(34, 1)[0]
    edge = (s.y - deep[None, :]) / 4
    light = np.where(edge > -1, -1.6, 0) + .5 * s.noise(20, 7) + .4
    return np.clip(deep, 4, 16), colours[np.clip(np.round(2.2 + light), 0, 3).astype(int)]


def bank(folder, earth_colours, turf_colours):
    global EARTH, TURF
    EARTH, TURF = rgb(earth_colours), rgb(turf_colours)
    whole = earth()
    save(np.roll(whole, -DRAPE, 0), f"{folder}/earth.png")
    crust = whole.copy()
    s = Sheet(W, H, 5)
    lip = np.clip(2.5 + 1.8 * s.noise(24, 1)[0], 1, 5)
    hang(s, lip, crust, np.broadcast_to(EARTH[6], (H, W, 3)), EARTH[1])
    save(crust, f"{folder}/earth_top.png")
    s = Sheet(W, H, 6)
    hang(s, *(lambda t: (t[0], whole, t[1]))(turf(s)), EARTH[0])
    save(whole, f"{folder}/earth_turf.png")


def ledge():
    rock = SLATE[face()]
    s = Sheet(W, H, 9)
    # Snow caught on the little shelves of the face: under each dark cleft foot, where the rock juts out again.
    tone = face()
    shelf = (np.roll(tone, 1, 0) <= 1) & (tone >= 3) & (s.noise(14, 6) > -.1)
    for d, colour in ((1, SNOW[2]), (0, SNOW[1])):
        rock[np.roll(shelf, -d, 0)] = colour
    save(np.roll(rock, -DRAPE, 0), "snow/ledge.png")
    deep, coat = drift(s)
    hang(s, deep, rock, coat, SLATE[1])
    save(rock, "snow/ledge_top.png")


def canyon():
    """The cave's broken face in sandstone, with level beds of paler and redder rock running through it."""
    s = Sheet(W, H, 51)
    tone = face().astype(float)
    # The beds dip and thin out, and each breaks off in places.
    depth = s.y + 11 * s.noise(4, 1) + 3 * s.noise(17, 5)
    beds = np.interp(depth % H, *BEDS) * np.clip(.75 + .8 * s.noise(7, 5), .1, 1.2)
    rock = SANDSTONE[calm(np.clip(np.round(tone * .8 + 1 + beds), 0, 7).astype(int))]
    save(np.roll(rock, -DRAPE, 0), "desert/canyon.png")
    deep, coat = drift(s, SAND)
    hang(s, deep, rock, coat, SANDSTONE[2])
    save(rock, "desert/canyon_top.png")


SANDSTONE = rgb(["6a492d", "765233", "84603b", "906841", "a2784c", "b38858", "c39966", "d2aa77"])
SAND = rgb(["b48f5e", "c5a06c", "d3b07b", "dfbf8a"])
# Rows of the face, and how much lighter the bed there is.
BEDS = ([0, 16, 22, 34, 39, 52, 58, 82, 92, 106, 112, 128, 134, 143], [.5, .5, -.6, -.6, .8, .8, -.8, -.8, .5, .5, -.4, -.4, .5, .5])

if __name__ == "__main__":
    canyon()
    bank("bank", WOOD_EARTH, WOOD_TURF)
    bank("swamp/bank", SWAMP_EARTH, SWAMP_TURF)
    ledge()
