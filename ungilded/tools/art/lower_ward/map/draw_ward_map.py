"""The lower ward as the Player remembers it: the two pictures of scenes/ui/ward_map.tscn. Drawn here from scratch.
ward_map.png holds the ward. ward_map_lit.png holds the light outline of each house the party can be inside.
Streets come from assets/world/screens/w1_ward.txt, houses from HOUSES in ../blocks/build_blocks.py, so run this again when either changes.
Eight pixels to a tile. The corner of the picture is tile CORNER; the scene's View has the same numbers.
Run from the project folder: python tools/art/lower_ward/map/draw_ward_map.py [folder]"""
import os, random, sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "blocks"))
from build_blocks import HOUSES
from sprites import SPRITES

ROOT = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
T, CORNER, SPAN = 8, (-1, -3), (49, 40)
W, H = SPAN[0] * T, SPAN[1] * T
PALETTE = {
    "ink": "0e1215", "night": "141a22", "dusk": "1b232c", "slate": "2c3742", "street": "3a4449", "worn": "566065", "stone": "7d8a90", "pale": "a3b0b6",
    "cream": "e6dcc6", "white": "fffaeb", "soot": "2a1f1a", "bark": "46331f", "wood": "7a5530", "straw": "b0803f", "gold": "fac457", "ember": "de7c34",
    "brick": "8c4636", "drain": "2f4d5c", "water": "4b7486", "haze": "2b2e48", "tower": "3f4166"}
RGB = {name: tuple(bytes.fromhex(code)) for name, code in PALETTE.items()}
KEYS = dict(zip("knds" "twSp" "cWob" "fyge" "rDAhT", ("ink", "night", "dusk", "slate", "street", "worn", "stone", "pale", "cream", "white", "soot", "bark",
                                                       "wood", "straw", "gold", "ember", "brick", "drain", "water", "haze", "tower")))
BAYER = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))

# How well he knows a house: fill, line, and the share of the line that is drawn. All others are faint.
KNOWN = {"A": ("bark", "straw", 1), "J": ("bark", "straw", 1), "T": ("soot", "wood", 0.97), "M": ("dusk", "stone", 0.93), "K": ("dusk", "stone", 0.93),
         "C": ("dusk", "stone", 0.93), "D": ("dusk", "stone", 0.93), "W": ("dusk", "stone", 0.93), "U": ("dusk", "stone", 0.93), "G": ("dusk", "slate", 0.93)}
FAINT = ("night", "slate", 0.6)
INSIDE = "AJTMG"
# Where he walks most, in tiles.
WAYS = [[(21.6, 11.5), (23.4, 12), (23.6, 22.4), (9.6, 22.4), (9.5, 9)], [(23.6, 22.4), (34, 22.4), (34.1, 19.4), (36, 17.4)], [(34, 22.4), (34, 33.4)],
        [(23.5, 12), (23, 2)], [(23.6, 22.4), (23.4, 26.4), (20.8, 26.5)], [(9.6, 22.8), (5.6, 23.8)], [(23.4, 26), (24, 32.4), (33, 32.4)]]
# Small pictures: name and the middle in tiles.
PICTURES = [("tavern", 16, 13.3), ("anvil", 7.5, 2.7), ("tub", 18.5, 25.7), ("barrel", 4.4, 9.9), ("barrel", 6.5, 9.9), ("queue", 19, 2.95), ("arch", 34.5, 7.9),
            ("sacks", 30.3, 18.6), ("stacks", 35, 1.6), ("oven", 20.5, 31), ("pump", 25, 25), ("stall", 28.1, 25), ("stall_b", 28.1, 27.5), ("lantern", 36.2, 15.8),
            ("hide", 37.2, 28.9), ("hide", 42.3, 28.9), ("hide", 44.7, 28.9), ("coal", 6, 29.6), ("coal", 6.1, 32), ("coal", 5.9, 34.4), ("steps", 34, 35.1)]


def at(x, y): return (x - CORNER[0]) * T, (y - CORNER[1]) * T


def loose(rect, r, step=7, sway=1.3):
    """The corners and sides of a rectangle as an unsteady hand draws them."""
    (x0, y0), (x1, y1) = at(rect[0], rect[1]), at(rect[0] + rect[2], rect[1] + rect[3])
    x0, y0, x1, y1 = x0 + 1, y0 + 1, x1 - 2, y1 - 2
    points = []
    for (ax, ay), (bx, by) in zip(((x0, y0), (x1, y0), (x1, y1), (x0, y1)), ((x1, y0), (x1, y1), (x0, y1), (x0, y0))):
        n = max(2, round((abs(bx - ax) + abs(by - ay)) / step))
        for i in range(n): points.append((ax + (bx - ax) * i / n + r.uniform(-sway, sway) * 0.8, ay + (by - ay) * i / n + r.uniform(-sway, sway) * 0.8))
    return [(round(x), round(y)) for x, y in points]


def outline(d, points, color, share, r, width=1):
    for a, b in zip(points, points[1:] + points[:1]):
        if r.random() < share: d.line((a, b), fill=color, width=width)


def streets():
    rows = open(os.path.join(ROOT, "assets/world/screens/w1_ward.txt"), encoding="utf-8").read().split("\n\n")[1].split("\n")
    ground, water = Image.new("L", (W, H)), Image.new("L", (W, H))
    for z, row in enumerate(rows):
        for x, tile in enumerate(row):
            if tile in "# ": continue
            (px, py) = at(x, z)
            (water if tile == "~" else ground).paste(255, (px, py, px + T, py + T))
    return [m.filter(ImageFilter.GaussianBlur(2.2)).point(lambda v: 255 if v > 118 else 0) for m in (ground, water)]


def sway(mask, r):
    """Shift each row and column by a pixel now and then, so that no edge is ruled."""
    out = Image.new("L", mask.size); shift = 0
    for y in range(0, H, 5):
        shift = max(-1, min(1, shift + r.choice((-1, 0, 1)))); out.paste(mask.crop((0, y, W, y + 5)), (shift, y))
    mask, out = out, Image.new("L", mask.size)
    for x in range(0, W, 5):
        shift = max(-1, min(1, shift + r.choice((-1, 0, 1)))); out.paste(mask.crop((x, 0, x + 5, H)), (x, shift))
    return out


def edge(mask): return ImageChops.subtract(mask.filter(ImageFilter.MaxFilter(3)), mask)


def stamp(picture, name, x, z):
    rows = SPRITES[name]; w, h = max(map(len, rows)), len(rows)
    px, py = at(x, z); px, py = round(px - w / 2), round(py - h / 2)
    for j, row in enumerate(rows):
        for i, key in enumerate(row):
            if key not in ". ": picture.putpixel((px + i, py + j), RGB[KEYS[key]] + (255,))


def fade(picture):
    """Thin the picture out toward its rim, pixel by pixel."""
    r = random.Random(5); pixels = picture.load()
    ragged = [[r.uniform(-5, 5) for _ in range(60)] for _ in range(4)]
    for y in range(H):
        for x in range(W):
            if not pixels[x, y][3]: continue
            left = (x + ragged[0][y // 8]) / 12; right = (W - 1 - x + ragged[1][y // 8]) / 26
            top = (y + ragged[2][x // 8]) / 26; low = (H - 1 - y + ragged[3][x // 8]) / 26
            if min(left, right, top, low) * 16 <= BAYER[y % 4][x % 4] + 0.5: pixels[x, y] = (0, 0, 0, 0)


def palace(d):
    """Far up the hill, in the haze: towers and one row of roofs, with no detail."""
    x, y = at(23, 0)
    d.polygon([(x - 34, y + 3), (x - 20, y - 5), (x + 20, y - 5), (x + 34, y + 3)], fill=RGB["haze"] + (255,))
    for dx, top, w in ((-14, 13, 5), (-5, 19, 5), (4, 22, 6), (13, 15, 5)):
        d.rectangle((x + dx, y - top + 4, x + dx + w - 1, y), fill=RGB["haze"] + (255,))
        d.polygon([(x + dx - 1, y - top + 4), (x + dx + w // 2, y - top - 2), (x + dx + w, y - top + 4)], fill=RGB["haze"] + (255,))


def stair(d, r):
    for i, z in enumerate((6.6, 5.7, 4.9, 4.1, 3.3, 2.6, 1.9, 1.3, 0.7, 0.2)):
        x0, y = at(21.35, z); x1, _ = at(24.65, z)
        d.line((x0 + r.randint(0, 2), y, x1 - r.randint(0, 2), y + r.choice((0, 0, 1))), fill=RGB["worn" if i < 5 else "slate"] + (255,))


def wall(d, r):
    x0, y0 = at(-1, -3); x1, y1 = at(3, 37)
    points = [(x0, y0)] + [(x1 - 3 + r.randint(-1, 2), y) for y in range(y0, y1 + 6, 6)] + [(x0, y1)]
    d.polygon(points, fill=RGB["ink"] + (255,))
    for a, b in zip(points[1:-1], points[2:-1]): d.line((a, b), fill=RGB["stone"] + (255,), width=2)
    for y in range(y0 + 4, y1, 7):
        for x in range(x0 + (y // 7 % 2) * 6, x1 - 8, 13):
            if r.random() < 0.55: d.line((x, y + r.randint(0, 1), x + r.randint(5, 9), y), fill=RGB["slate"] + (255,))


def draw():
    picture = Image.new("RGBA", (W, H)); d = ImageDraw.Draw(picture); r = random.Random(11)
    ground, water = [sway(m, random.Random(3)) for m in streets()]
    d.rectangle((0, *at(0, -0.4)[1:], W, H), fill=RGB["ink"] + (255,))
    palace(d)
    shapes = {}
    for name, x, z, w, h, *_ in sorted(HOUSES, key=lambda house: house[0] in KNOWN):
        if z < 0: continue
        fill, line, share = KNOWN.get(name, FAINT); points = shapes[name] = loose((x, z, w, h), random.Random(name))
        d.polygon(points, fill=RGB[fill] + (255,))
        if name not in KNOWN:
            # A few strokes for a roof he has only walked past.
            for _ in range(w * h // 7):
                sx, sy = at(x + r.uniform(0.4, w - 1.3), z + r.uniform(0.5, h - 0.5)); d.line((sx, sy, sx + r.randint(3, 7), sy - r.randint(0, 2)), fill=RGB["dusk"] + (255,))
        outline(d, points, RGB[line] + (255,), share, r)
    picture.paste(RGB["ink"] + (255,), (0, 0), edge(ground))
    picture.paste(RGB["street"] + (255,), (0, 0), ground)
    trodden = Image.new("L", (W, H)); t = ImageDraw.Draw(trodden)
    for way in WAYS:
        for (ax, ay), (bx, by) in zip(way, way[1:]):
            n = int(abs(bx - ax) + abs(by - ay)) * 4 + 1
            for i in range(n + 1):
                x, y = at(ax + (bx - ax) * i / n, ay + (by - ay) * i / n); x += r.uniform(-1.6, 1.6); y += r.uniform(-1.6, 1.6); s = r.uniform(1.5, 3.6)
                t.ellipse((x - s, y - s, x + s, y + s), fill=255)
    solid = trodden.load()
    for y in range(H):
        for x in range(W):
            if solid[x, y] and BAYER[y % 4][x % 4] >= 12: solid[x, y] = 0
    picture.paste(RGB["worn"] + (255,), (0, 0), ImageChops.multiply(trodden, ground))
    g = ground.load()
    for _ in range(420):
        x, y, n = r.randrange(4, W - 6), r.randrange(4, H - 4), r.randint(1, 3)
        if g[x, y] and g[x + n, y]: d.line((x, y, x + n, y), fill=RGB[r.choice(("slate", "slate", "worn"))] + (255,))
    picture.paste(RGB["stone"] + (255,), (0, 0), edge(water)); picture.paste(RGB["drain"] + (255,), (0, 0), water)
    for z in (30.7, 31.8, 32.7, 33.8, 34.9):
        x, y = at(36.4 + r.random(), z); d.line((x, y, x + 5, y), fill=RGB["water"] + (255,)); d.line((x + 6, y + 1, x + 9, y + 1), fill=RGB["water"] + (255,))
    stair(d, r); wall(d, r)
    for name, x, z in PICTURES: stamp(picture, name, x, z)
    fade(picture)
    lit = Image.new("RGBA", (W, H)); light = ImageDraw.Draw(lit)
    for name in INSIDE: outline(light, shapes[name], RGB["cream"] + (255,), 1, r, 2)
    return picture, lit


def check(picture):
    allowed = set(RGB.values()); off = {p[:3] for p in picture.getdata() if p[3]} - allowed
    assert not off and {p[3] for p in picture.getdata()} <= {0, 255}, off


if __name__ == "__main__":
    folder = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "assets/ui/ward_map")
    os.makedirs(folder, exist_ok=True)
    for name, picture in zip(("ward_map.png", "ward_map_lit.png"), draw()):
        check(picture); picture.save(os.path.join(folder, name))
