"""The lower ward as the Player remembers it: the two pictures of scenes/ui/ward_map.tscn. Drawn here from scratch.
ward_map.png holds the ward and the city it is cut from. ward_map_lit.png holds the light outline of each house the party can be inside.
Streets come from assets/world/screens/w1_ward.txt and houses from HOUSES in ../blocks/build_blocks.py, so run this again when either changes.
Eight pixels to a tile. The corner of the picture is tile CORNER; the scene's View has the same number.
Run from the project folder: python tools/art/lower_ward/map/draw_ward_map.py [folder]"""
import ast, os, random, sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
from sprites import SPRITES

ROOT = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
T, CORNER, SPAN = 8, (-24, -9), (112, 56)
W, H = SPAN[0] * T, SPAN[1] * T
PALETTE = {
    "ink": "0e1215", "night": "141a22", "dusk": "1b232c", "slate": "2c3742", "street": "3a4449", "worn": "566065", "stone": "7d8a90", "pale": "a3b0b6",
    "cream": "e6dcc6", "white": "fffaeb", "soot": "2a1f1a", "bark": "46331f", "wood": "7a5530", "straw": "b0803f", "gold": "fac457", "ember": "de7c34",
    "brick": "8c4636", "drain": "2f4d5c", "water": "4b7486", "haze": "2b2e48", "tower": "3f4166"}
RGB = {name: tuple(bytes.fromhex(code)) for name, code in PALETTE.items()}
KEYS = dict(zip("knds" "twSp" "cWob" "fyge" "rDAhT", ("ink", "night", "dusk", "slate", "street", "worn", "stone", "pale", "cream", "white", "soot", "bark",
                                                       "wood", "straw", "gold", "ember", "brick", "drain", "water", "haze", "tower")))
BAYER = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))


def houses():
    """HOUSES read as text, since running build_blocks.py builds the ward."""
    tree = ast.parse(open(os.path.join(HERE, "..", "blocks", "build_blocks.py"), encoding="utf-8").read())
    return next(ast.literal_eval(n.value) for n in tree.body if isinstance(n, ast.Assign) and getattr(n.targets[0], "id", "") == "HOUSES")


# He walks past these and guesses how far back they go, so that their ends do not line up.
GUESSED = {"N": 1.8, "F": 0.6, "R": 1.3, "a": 0.7}
HOUSES = [(name, x, z, w + GUESSED.get(name, 0), h) for name, x, z, w, h, *_ in houses()]
# How well he knows a house: fill, line, and the share of the line that is drawn. All others are faint.
KNOWN = {"A": ("bark", "straw", 1), "J": ("bark", "straw", 1), "T": ("soot", "wood", 0.97), "M": ("dusk", "stone", 0.93), "K": ("dusk", "stone", 0.93),
         "C": ("dusk", "stone", 0.93), "D": ("dusk", "stone", 0.93), "W": ("dusk", "stone", 0.93), "U": ("dusk", "stone", 0.93), "G": ("dusk", "slate", 0.93)}
FAINT = ("night", "slate", 0.6)
INSIDE = "AJTMG"
# Where he walks most, in tiles.
WAYS = [[(21.6, 11.5), (23.4, 12), (23.6, 22.4), (9.6, 22.4), (9.5, 9)], [(23.6, 22.4), (34, 22.4), (34.1, 19.4), (34.9, 18.4)], [(34, 22.4), (34, 33.4)],
        [(23.5, 12), (23, 2)], [(23.6, 22.4), (23.4, 26.4), (20.8, 26.5)], [(9.6, 22.8), (5.6, 23.8)], [(23.4, 26), (24, 32.4), (33, 32.4)]]
# The streets that go on where the party can't: width and points, in tiles.
BEYOND = [(4, [(23, 0.5), (23, -10)]), (2, [(38, 0), (38.3, -4), (40, -10)]), (3, [(39, 22.5), (47, 22.4), (58, 21.4), (72, 23.6), (90, 22)]),
          (2, [(6, 28), (6, 36), (7.4, 41), (7, 48)]), (2, [(26, 15), (28, 15)]), (4, [(34, 36), (34.4, 40), (33, 48)]), (3, [(39, 32.6), (47, 32.6), (55, 33.6), (67, 31), (90, 35)]),
          (2.2, [(55, -10), (56.4, 4), (55.4, 12), (57, 22), (55, 33), (57.5, 48)]), (2, [(70, -10), (68, 6), (70.5, 23), (67, 31), (69, 48)]), (1.6, [(56.4, 4), (63, 5.6), (68, 6), (80, 3), (90, 5)]),
          (1.4, [(55.4, 12), (62, 13.6), (69, 14)]), (1.4, [(50.5, 22), (50, 14), (55.4, 12)]), (1.4, [(63, 22), (62, 27), (61.5, 32)]), (1.5, [(38.5, -2.4), (47, -2), (55.8, -3.4)]),
          (1.4, [(34.4, 40), (44, 41.5), (56, 40.4)]), (1.4, [(48.6, 33), (49.4, 41)]), (1.4, [(56.4, 41), (68, 39.6), (90, 43)]), (1.4, [(7.4, 41), (16, 42.4), (33.4, 43)]), (1.4, [(25, -4), (32, -3.4), (38.3, -4)]),
          (1.4, [(3, -3.6), (13, -3), (21, -4.2)]), (1.4, [(76, 3), (77, 14), (75, 23), (77, 33)])]
DRAIN = [(37.5, 34), (37.6, 40), (39, 48)]
# Small pictures: name and the middle in tiles.
PICTURES = [("tavern", 16, 13.3), ("anvil", 7.5, 2.7), ("tub", 18.5, 25.7), ("barrel", 4.4, 9.9), ("barrel", 6.5, 9.9), ("queue", 19, 2.95), ("arch", 34.5, 7.9),
            ("sack", 30.92, 18.6), ("stacks", 35, 1.6), ("oven", 20.5, 31), ("pump", 25, 25), ("stall", 28.1, 24.85), ("stall_b", 28.1, 26.4),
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
            # The chapel's front door stands out one tile into the court.
            if tile in "# " and not (tile == "#" and row[x - 1:x] in tuple(":,") and row[x + 1:x + 2] in tuple(":,")): continue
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


def deep(x, z, r=None):
    """How far a tile lies outside the part he walks, 0 inside it. Uneven, so that no ring shows."""
    out = max(-z, z - 37, x - 47, 0)
    return max(0, out + (r.uniform(-4, 5) if r else 0)) if out else 0


def carved(way, width, r):
    mask = Image.new("L", (W, H)); d = ImageDraw.Draw(mask); shape = []
    for (ax, ay), (bx, by) in zip(way, way[1:]):
        n = max(2, int((abs(bx - ax) + abs(by - ay)) / 1.2))
        for i in range(n + 1): x, y = at(ax + (bx - ax) * i / n, ay + (by - ay) * i / n); shape.append((x + r.uniform(-0.8, 0.8), y + r.uniform(-0.8, 0.8)))
    d.line(shape, fill=255, width=round(width * T))
    for x, y in shape[1:-1]: s = width * T / 2; d.ellipse((x - s, y - s, x + s, y + s), fill=255)
    return mask


def dim(picture, mask, r, near, mid, far):
    """Paint the mask, darker the further it lies from the part he walks."""
    pull = Image.new("L", (W // 24 + 1, H // 24 + 1)); pull.putdata([r.randint(0, 255) for _ in range(pull.width * pull.height)])
    pull = pull.resize((W, H), Image.BICUBIC).load(); pixels, out = mask.load(), picture.load()
    for y in range(H):
        for x in range(W):
            if not pixels[x, y]: continue
            away = deep(x / T + CORNER[0], y / T + CORNER[1]) + pull[x, y] / 18 - 7 + BAYER[y % 4][x % 4] / 7
            color = near if away < 5 else mid if away < 18 else far
            if color: out[x, y] = RGB[color] + (255,)


def city(picture, d, taken, r):
    """More roofs than he can name, packed between the lanes and looser the further they lie."""
    free = [[not taken.getpixel((min(W - 1, gx * 4 + 2), min(H - 1, gy * 4 + 2))) for gx in range(W // 4)] for gy in range(H // 4)]
    for gy in range(H // 4):
        for gx in range(W // 4):
            if not free[gy][gx]: continue
            want, tall = r.randint(5, 15), r.randint(5, 13); w = h = 1
            while w < want and gx + w < W // 4 and free[gy][gx + w]: w += 1
            while h < tall and gy + h < H // 4 and all(free[gy + h][gx:gx + w]): h += 1
            for y in range(gy, gy + h): free[y][gx:gx + w] = [False] * w
            if min(w, h) < 2: continue
            x, z = CORNER[0] + gx / 2, CORNER[1] + gy / 2; far = deep(x + w / 4, z + h / 4, r)
            roof(picture, d, (x, z, w / 2, h / 2), far, r)


def roof(picture, d, rect, far, r):
    x, z, w, h = rect; points = loose(rect, r, sway=1.3 + min(far, 20) / 12)
    if far < 7: d.polygon(points, fill=RGB["night"] + (255,))
    elif far < 17: d.polygon(points, fill=RGB["ink"] + (255,))
    line = "slate" if far < 13 else "dusk"
    outline(d, points, RGB[line] + (255,), max(0.22, 0.72 - far / 34), r)
    if min(w, h) >= 2.5 and r.random() < 0.8 - far / 40:
        (ax, ay), (bx, by) = (at(x + 0.8, z + h / 2), at(x + w - 0.8, z + h / 2)) if w > h else (at(x + w / 2, z + 0.8), at(x + w / 2, z + h - 0.8))
        d.line((ax, ay + r.randint(-1, 1), bx, by + r.randint(-1, 1)), fill=RGB["dusk"] + (255,))
    if min(w, h) >= 2 and r.random() < 0.34:
        cx, cy = at(x + r.uniform(0.6, w - 0.8), z + r.uniform(0.6, h - 0.7)); cx, cy = round(cx), round(cy)
        d.rectangle((cx, cy, cx + 2, cy + 2), fill=RGB[line] + (255,))
        if far < 22 and r.random() < 0.6:
            for i in range(r.randint(3, 6)): d.point((cx + 1 + (i // 2 + i % 3) % 4, cy - 2 - i * 2), fill=RGB[line] + (255,)); d.point((cx + 2 + (i // 2 + i % 3) % 4, cy - 2 - i * 2), fill=RGB[line] + (255,))


def stair(d, r):
    z = 6.7
    while z > CORNER[1]:
        x0, y = at(21.35, z); x1, _ = at(24.65, z)
        d.line((x0 + r.randint(0, 2), y, x1 - r.randint(0, 2), y + r.choice((0, 0, 1))), fill=RGB["worn" if z > 2.5 else "street" if z < 0 else "slate"] + (255,)); z -= 0.75


def wall(picture, d, r):
    """The one hard edge. It runs out of the picture both ways, and he knows nothing past it."""
    x0, x1 = at(0, 0)[0], at(3, 0)[0]; east, west, lean = [], [], 0
    for y in range(0, H + 7, 6):
        lean = max(-2, min(2, lean + r.choice((-1, 0, 0, 1)))); east.append((x1 - 2 + r.randint(-1, 1), y)); west.append((x0 - 3 + lean + r.randint(-1, 1), y))
    d.polygon(east + west[::-1], fill=RGB["slate"] + (255,))
    for y in range(3, H, 6):
        for x in range(x0 + (y // 6 % 2) * 5 - 1, x1 - 7, 11):
            if r.random() < 0.8: d.line((x, y + r.randint(0, 1), x + r.randint(5, 8), y), fill=RGB[r.choice(("dusk", "dusk", "street"))] + (255,))
    for a, b in zip(east, east[1:]): d.line((a, b), fill=RGB["stone"] + (255,), width=2)
    for a, b in zip(west, west[1:]): d.line((a, b), fill=RGB["ink"] + (255,), width=3)
    for i, y in enumerate(range(5, H, 9)): d.rectangle((x0 - 2, y, x0 + 1, y + 4), fill=RGB["street"] + (255,))


def draw():
    picture = Image.new("RGBA", (W, H)); d = ImageDraw.Draw(picture); r = random.Random(11)
    ground, water = [sway(m, random.Random(3)) for m in streets()]
    shapes, lanes, taken = {}, Image.new("L", (W, H)), Image.new("L", (W, H))
    for width, way in BEYOND: lanes = ImageChops.lighter(lanes, carved(way, width, r))
    stream = carved(DRAIN, 3, r); lanes = ImageChops.subtract(lanes, ImageChops.lighter(ground, water)); block = ImageDraw.Draw(lanes)
    for name, x, z, w, h, *_ in HOUSES:
        if name.isupper(): block.rectangle((*at(x, z), at(x + w, 0)[0] - 1, at(0, z + h)[1] - 1), fill=0)
    for mask in (ground, water, lanes, stream): taken = ImageChops.lighter(taken, mask)
    t = ImageDraw.Draw(taken); t.rectangle((0, 0, at(3, 0)[0] - 1, H), fill=255)
    for _, x, z, w, h, *_ in HOUSES: t.rectangle((*at(x, z), at(x + w, 0)[0] - 1, at(0, z + h)[1] - 1), fill=255)
    d.rectangle((*at(3, 0), *at(47, 38)), fill=RGB["ink"] + (255,))
    city(picture, d, taken, r)
    for name, x, z, w, h, *_ in sorted(HOUSES, key=lambda house: house[0] in KNOWN):
        if z < -9: continue
        fill, line, share = KNOWN.get(name, FAINT); points = shapes[name] = loose((x, z, w, h), random.Random(name))
        d.polygon(points, fill=RGB[fill] + (255,))
        if name not in KNOWN:
            # A few strokes for a roof he has only walked past.
            for _ in range(int(w * h / 7)):
                sx, sy = at(x + r.uniform(0.4, w - 1.3), z + r.uniform(0.5, h - 0.5)); d.line((sx, sy, sx + r.randint(3, 7), sy - r.randint(0, 2)), fill=RGB["dusk"] + (255,))
        outline(d, points, RGB[line] + (255,), share, r)
    dim(picture, lanes, random.Random(8), "slate", "dusk", "night"); dim(picture, stream, random.Random(9), "drain", "drain", "dusk")
    on = ImageChops.lighter(lanes, stream).filter(ImageFilter.MaxFilter(5))
    picture.paste(RGB["ink"] + (255,), (0, 0), ImageChops.subtract(edge(ground), on))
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
    picture.paste(RGB["stone"] + (255,), (0, 0), ImageChops.subtract(edge(water), stream.filter(ImageFilter.MaxFilter(5)))); picture.paste(RGB["drain"] + (255,), (0, 0), water)
    for z in (30.7, 31.8, 32.7, 33.8, 34.9):
        x, y = at(36.4 + r.random(), z); d.line((x, y, x + 5, y), fill=RGB["water"] + (255,)); d.line((x + 6, y + 1, x + 9, y + 1), fill=RGB["water"] + (255,))
    stair(d, r); wall(picture, d, r)
    for name, x, z in PICTURES: stamp(picture, name, x, z)
    lit = Image.new("RGBA", (W, H)); light = ImageDraw.Draw(lit)
    for name in INSIDE: outline(light, shapes[name], RGB["cream"] + (255,), 1, r, 2)
    return picture, lit


def check(picture):
    allowed = set(RGB.values()); off = {p[:3] for p in picture.get_flattened_data() if p[3]} - allowed
    assert not off and {p[3] for p in picture.get_flattened_data()} <= {0, 255}, off


if __name__ == "__main__":
    folder = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "assets/ui/party")
    os.makedirs(folder, exist_ok=True)
    for name, picture in zip(("ward_map.png", "ward_map_lit.png"), draw()):
        check(picture); picture.save(os.path.join(folder, name))
