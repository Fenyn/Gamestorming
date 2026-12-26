"""Paint the atlas of the ward's street kit, 512 x 512, 64 pixels to a metre.

    python draw_atlas.py

Only the ward's palette (design guide, section 5). Dirt is in the paint, not in vertex colours. Writes atlas.png and regions.json.
"""
import json, math, random
from pathlib import Path
from PIL import Image

HERE = Path(__file__).parent
S = 512
R = {
    "stone": "12171a 1a2124 242c2f 30393b 3e4847",
    "cobble": "181b24 20242f 2a2f3b 353b48 424956",
    "wood": "1c1613 2b211b 3d3026 504032 645240",
    "brick": "241917 35231f 482f29 5b3c33 6e4a3d",
    "plaster": "3f372f 51473c 63584a 756959",
    "iron": "1a1c21 282b31 3a3e45",
    "copper": "30211a 453024 5c4231 704c25 916e46",
    "cloth": "353034 4a4447 625a59 7c7370",
    "moss": "090b04 141b0b 1f2815 2c3a20",
    "lamp": "e0641a ffa53a ffe08a",
}
R = {k: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in v.split()] for k, v in R.items()}
REGIONS, shelf, closed = {}, [0, 0, 0], []
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
px = img.load()


def paint(name, w, h, f):
    """f(x, y) gives (ramp, step), or None for a hole."""
    gap = next((c for c in closed if c[0] + w <= S and h <= c[2]), None)
    if gap is None and shelf[0] + w > S:
        closed.append(list(shelf))
        shelf[0], shelf[1], shelf[2] = 0, shelf[1] + shelf[2], 0
    ox, oy = (gap or shelf)[:2]
    REGIONS[name] = [ox, oy, w, h]
    if gap:
        gap[0] += w
    else:
        shelf[0] += w
        shelf[2] = max(shelf[2], h)
    assert oy + h <= S, name
    for y in range(h):
        for x in range(w):
            spot = f(x, y)
            if spot is None:
                continue
            ramp, step = spot
            px[ox + x, oy + y] = R[ramp][max(0, min(len(R[ramp]) - 1, int(step)))] + (255,)


def noise(seed, cx, cy, w=128, h=128):
    """Wrapping value noise, 0..1, in cells of cx by cy pixels."""
    rnd = random.Random(str(seed))
    nx, ny = max(1, w // cx), max(1, h // cy)
    g = [[rnd.random() for _ in range(nx)] for _ in range(ny)]

    def at(x, y):
        fx, fy = x / cx, y / cy
        i, j = math.floor(fx), math.floor(fy)
        u, v = fx - i, fy - j
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        a, b, c, d = g[j % ny][i % nx], g[j % ny][(i + 1) % nx], g[(j + 1) % ny][i % nx], g[(j + 1) % ny][(i + 1) % nx]
        return (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v
    return at


def timber(name, base, w=128, h=32, tones=None):
    """Hewn wood. The grain runs along x: long broad streaks, a few splits, a knot or two. tones: other colours for the steps."""
    rnd = random.Random(name)
    broad, fine, stain = noise(name, 32, 4), noise(name + "f", 16, 2), noise(name + "s", 32, 16)
    knots = [(rnd.randrange(10, w - 10), rnd.randrange(5, h - 5)) for _ in range(2)]
    splits = [(rnd.randrange(w - 40), rnd.randrange(2, h - 2), rnd.randrange(16, 40)) for _ in range(4)]

    def f(x, y):
        for kx, ky in knots:
            d = math.hypot((x - kx) / 1.9, y - ky)
            if d < 1.4:
                return "wood", base - 1.6
            if d < 2.6:
                return "wood", base - 0.7
        for sx, sy, n in splits:
            if y == sy + int(1.2 * math.sin(x * 0.16)) and sx < x < sx + n:
                return "wood", base - 1.7
        return "wood", base + (broad(x, y) - 0.5) * 2.2 + (fine(x, y) - 0.5) * 0.7 - max(0, stain(x, y) - 0.62) * 4
    paint(name, w, h, f if tones is None else lambda x, y: tones[max(0, min(len(tones) - 1, int(f(x, y)[1])))])


timber("timber_a", 2.7)
timber("timber_b", 1.9)
n = noise("edge", 8, 4)
paint("timber_edge", 128, 8, lambda x, y: ("wood", 3.0 + n(x, y) * 1.9))
paint("endgrain", 16, 16, lambda x, y: ("wood", 1.2 + (math.hypot(x - 7, y - 8) % 3.2 > 1.7) * 1.7 - (abs(x - y) < 1 and x > 7) * 3))

g, g2 = noise("sl", 16, 16), noise("sl2", 4, 4)
paint("stone_a", 64, 64, lambda x, y: ("stone", 3.0 + (g(x, y) - 0.5) * 2.4 + (g2(x, y) - 0.5) * 1.2))
paint("stone_b", 64, 64, lambda x, y: ("stone", 1.9 + (g(y, x) - 0.5) * 2.2 + (g2(y, x) - 0.5) * 1.3))
paint("stone_edge", 64, 8, lambda x, y: ("stone", 3.7 + g2(x, y) * 1.5))
paint("kerb_a", 64, 32, lambda x, y: ("stone", 2.8 + (g(x, y) - 0.5) * 2.2 + (g2(x, y) - 0.5) * 1.1))
paint("kerb_edge", 64, 8, lambda x, y: ("stone", 3.5 + g2(x, y) * 1.5))
paint("kerb_lip", 64, 8, lambda x, y: ("plaster", 0.4 + g(x, 3) * 1.5) if g(x, 9) > 0.36 else ("stone", 4))


def water(x, y):
    """Dark water with a long pale shine across it and a few short ripples."""
    wave = 2.2 * math.sin(x * 0.2) + 1.2 * math.sin(x * 0.47)
    band = (y + wave) % 32
    if 9 < band < 12 and g(x * 2, 5) > 0.3:
        return "plaster", 2 if 10 < band < 11.4 and g2(x, 9) > 0.35 else 0
    if 21 < band < 22.2 and g2(x // 3 * 3, 40) > 0.5:
        return "stone", 4
    return "stone", 1.2 + g(x * 2, y) * 1.6


paint("water", 64, 32, water)
sud = noise("suds", 16, 8, 96, 64)
paint("suds", 96, 52, lambda x, y: ("cloth", 1.6 + sud(x, y) * 1.8) if sud(x, y) + (g2(x, y) - 0.5) * 0.25 > 0.66 else ("stone", 1.6 + g(x, y) * 1.8))

i1 = noise("iron", 16, 16)
rust = noise("rust", 16, 16)


def metal(x, y, lift=0.0):
    if rust(x, y) > 0.72:
        return "copper", 0.6 + rust(x, y)
    return "iron", 0.7 + i1(x, y) * 1.2 + lift


paint("iron", 32, 32, metal)
paint("iron_edge", 32, 8, lambda x, y: ("iron", 1.75 + g2(x, y) * 1.2))


def strap(x, y):
    """A hoop or strap with a rivet every 16 pixels, light on its upper lip."""
    u = x % 16
    if 6 <= u <= 8 and 2 <= y <= 4:
        return "iron", 2 if y < 4 and u < 8 else 0
    if y == 0:
        return "iron", 2
    if y == 6:
        return "iron", 0
    return metal(x, y)


paint("strap", 64, 7, strap)


def staves(x, y):
    """Eight staves, 8 pixels wide, one of them a pale new repair. Soot and damp climb from the foot (y 63)."""
    k, e = x // 8, x % 8
    if e == 7:
        return "wood", 0
    tone = [0.1, -0.5, 0.5, 1.3, -0.2, -0.7, 0.3, -0.1][k]
    s = 2.3 + tone + (stave_n(x * 4 + k * 13, y) - 0.5) * 2.2 + (0.8 if e == 0 else 0)
    s -= max(0, y - 42 + 5 * math.sin(x * 0.5)) * 0.11
    return "wood", s


stave_n = noise("stave", 16, 16)
paint("staves", 64, 64, staves)


def lid(x, y):
    d = math.hypot(x - 23.5, y - 23.5)
    if d < 2.6:
        return "wood", 0
    if (x + 3) % 11 == 0:
        return "wood", 0
    return "wood", 2.5 + ((x + 3) // 11) % 2 * 0.7 + (stave_n(x, y * 3) - 0.5) * 1.8 - (d > 20) * 1.3


paint("lid", 48, 48, lid)


def pipe(ramp, body, shine):
    """A pipe: along x, once round over y. y 0 is the side that faces up or out. Calm bands of shade, a long shine, a few broad
    patches of rust (iron) or verdigris (copper, next to its joints at both ends of the strip)."""
    broad, ragged = noise(ramp + "p", 32, 16), noise(ramp + "q", 8, 8)

    def f(x, y):
        v = (y + 32) % 64 - 32
        if ramp == "iron":
            # Rust eats in from the joint at the west end and hangs under the middle. The top stays bare iron.
            d = (ragged(x, y) - 0.5) * 9
            joint, belly = x + d - 11 - abs(v) * 0.15, abs(x - 84) * 0.5 + abs(v - 19) + d - 11
            if min(joint, belly) < 0:
                return "copper", 1 if min(joint, belly) < -5 else 0
        else:
            wear = (ragged(x, y) - 0.5) * 10
            d = min(min(x, 127 - x) + abs(v) * 0.12 - 8, abs(x - 46) * 0.6 + abs(v + 6) * 0.7 - 7, abs(x - 92) * 0.5 + abs(v - 9) - 8) + 7 + wear
            if d < 7:
                return ("moss", 3) if d > 4 else ("stone", 3.6)
        tone = "brick" if ramp == "copper" else ramp
        if v in (-5, -4) and 0.3 < broad(x, 3):
            return tone, shine
        return tone, body - (abs(v + 3) / 32) ** 1.5 * body + (broad(x, y) - 0.5) * 0.7
    return f


paint("pipe_iron", 128, 64, pipe("iron", 2.2, 2))
paint("pipe_copper", 128, 64, pipe("copper", 3.1, 4))

c1, c2 = noise("cv", 32, 16), noise("cv2", 8, 4)
PATCH = [(18, 8, 41, 29, "copper", 1.3), (76, 24, 101, 49, "plaster", 0.6), (108, 3, 122, 19, "wood", 2.6)]


def canvas(x, y):
    """A faded awning: broad stripes that hardly differ now, three patches with a few thick uneven stitches, soot from the hem (y 63)."""
    for n, (a, b, c, d, ramp, s) in enumerate(PATCH):
        if a <= x <= c and b <= y <= d:
            rim = min(x - a, c - x, y - b, d - y)
            along = x - a if rim in (y - b, d - y) else y - b
            if rim < 2 and (along + n * 3) % 11 < 3 and (along // 11 + n) % 3:
                return "plaster", 2.4
            return ramp, s + (c1(x, y) - 0.5) - (rim == 0) * 0.9
    light = (x // 16) % 2
    s = (2.2 if light else 2.0) + (c1(x, y) - 0.5) * 1.3 - max(0, y - 44) * 0.07
    return ("plaster" if light else "brick"), s


paint("canvas", 128, 64, canvas)


def shingle(x, y):
    row, e = y // 10, y % 10
    u = (x + row * 7) % 12
    if e == 9 or u == 11:
        return "wood", 0
    return "wood", 1.4 + ((x + row * 7) // 12 * 5 + row * 3) % 4 * 0.55 + (e < 1) * 0.6 + (c2(x, y) - 0.5) * 1.6


paint("shingle", 64, 40, shingle)
paint("sacking", 32, 32, lambda x, y: ("plaster", 0.45 + g(x // 2 * 2, y // 2 * 2) * 2.1))
paint("blanket", 64, 32, lambda x, y: ("cloth", 1.2 + c1(x, y) * 1.6 + (y % 16 in (3, 4, 7)) * 1.2 + (c2(x, y) - 0.5)))
paint("tick", 64, 32, lambda x, y: ("plaster", 0.9 + c2(x, y) * 1.8 + (x % 10 == 0) * 0.9 - max(0, c1(x, y) - 0.6) * 4))
paint("linen", 32, 32, lambda x, y: ("plaster", 1.6 + c2(x, y) * 2.2))
paint("straw", 32, 32, lambda x, y: ("copper", 1 + 4 * c2((x * 3 + y) % 128, (y * 2 - x) % 128) - ((x + y * 2) % 7 == 0)))


def food(name, ramp, base):
    paint(name, 16, 16, lambda x, y: (ramp, base + 1.4 - y * 0.14 + (g2(x, y) - 0.5) * 1.1 + (1.2 if 4 <= x <= 6 and 3 <= y <= 5 else 0)))


food("loaf", "copper", 2.7)
food("turnip", "plaster", 2.4)
food("onion", "copper", 3.2)
paint("apple", 16, 16, lambda x, y: ("wood", 0.8) if math.hypot(x - 11, y - 8) < 3 else ("brick", 3.4 - y * 0.12 + (g2(x, y) - 0.5)))


def cracked(x, y):
    """A clay pot, once round, with a long crack and a mended seam of rivets."""
    if x == 9 + int(3 * math.sin(y * 0.7)) or (y == 12 and 9 < x < 17):
        return "stone", 0
    if x in (24, 25) and y % 6 in (2, 3):
        return "iron", 2
    return "brick", 3.6 - y * 0.06 + (c2(x, y) - 0.5) * 1.2


paint("pot", 48, 24, cracked)
paint("rope", 32, 8, lambda x, y: ("copper", 2.6 + ((x + y) % 4 < 2) * 1.4 - (y in (0, 7)) * 1.5))
paint("glass", 16, 16, lambda x, y: ("lamp", 2 if 2 < x < 13 and y > 3 else 1))


def streak(seed, w, h):
    """Soot or damp that runs down a wall from the top edge: solid tongues with stepped ends, black at the source, then dark grey."""
    n1 = noise(seed, 4, 64, w, 64)

    def f(x, y):
        x, y = x // 4 * 4 + 1.5, y // 2 * 2
        side = 1 - abs(x - w / 2 + 0.5) / (w / 2)
        reach = (0.3 + 0.7 * n1(x, 0)) * h * min(1, 0.25 + side * 1.5)
        return None if y >= reach else ("stone", 0 if y < reach * 0.38 and side > 0.3 else 1)
    return f


def puddle(w, h, seed):
    """Wet paving: solid patches with a stepped edge, nearly black in the middle."""
    n1 = noise(seed, 16, 16, 256, 256)

    def f(x, y):
        bx, by = x // 4 * 4 + 2, y // 4 * 4 + 2
        d = math.hypot((bx - w / 2) / (w / 2), (by - h / 2) / (h / 2)) + (n1(bx, by) - 0.5) * 0.75
        if d > 0.8:
            return None
        if d > 0.5:
            return "stone", 1
        return ("stone", 3) if y % 10 == 3 and n1(x // 8 * 8, y * 3) > 0.74 else ("stone", 0)
    return f


paint("soot", 32, 64, streak("soot", 32, 64))
paint("soot_wide", 64, 48, streak("soot_wide", 64, 48))
paint("wet", 176, 160, puddle(176, 160, "wet"))
paint("wet_small", 72, 64, puddle(72, 64, "wet_small"))
paint("drip", 8, 32, lambda x, y: ("plaster", 2.5 if x == 3 else 1) if 2 <= x <= 5 and (x + y * 3) % 11 else None)


# ---- the overhead things
def daub(x, y):
    """Plaster between timbers: grey-brown, sooty at the top, a bare patch of laths."""
    if math.hypot((x - 44) / 11, (y - 46) / 8) + (g2(x, y) - 0.5) * 0.5 < 1:
        return "wood", 0.6 + (y % 4 < 2) * 1.6
    return "plaster", 1.7 + (g(x, y) - 0.5) * 1.6 - max(0, 14 - y) * 0.1


paint("daub", 64, 64, daub)
paint("daub_b", 64, 64, lambda x, y: ("plaster", 1.6 + (g(y, x) - 0.5) * 1.7 - max(0, 14 - y) * 0.1 - max(0, y - 50) * 0.06))


def pane(x, y):
    """A leaded window, lit from inside."""
    if x in (0, 23) or y in (0, 31) or (x + y) % 12 == 0 or (x - y) % 12 == 0:
        return "wood", 0
    return "lamp", 0 if c2(x * 3, y * 3) < 0.4 else 1


paint("pane", 24, 32, pane)


def washing(kind, ramp, base, w, h):
    folds = noise(kind, 8, 32, w, 64)

    def f(x, y):
        u = (x + 0.5) / w
        if kind == "wash_shirt" and (y > 13 and not 0.24 < u < 0.76 or y < 4 and 0.4 < u < 0.6):
            return None
        if kind == "wash_breeches" and y > 14 and abs(u - 0.5) < 0.07 + y * 0.002:
            return None
        if y > h - 3 - 4 * folds(x, 20) and kind != "wash_breeches":
            return None
        if kind == "wash_sheet" and 30 < x < 41 and 26 < y < 38:
            return "copper", 1.4 - (x in (31, 40) or y in (27, 37)) * 1
        if kind == "wash_breeches" and 4 < x < 11 and 20 < y < 28:
            return "cloth", 2
        return ramp, base + (folds(x, y) - 0.5) * 2.4 - max(0, y - h * 0.7) * 0.06
    paint(kind, w, h, f)


washing("wash_sheet", "cloth", 2.3, 56, 56)
washing("wash_shirt", "plaster", 2.4, 40, 36)
washing("wash_breeches", "wood", 2.6, 24, 38)
washing("wash_rag", "brick", 2.4, 20, 26)
washing("wash_cloth", "copper", 1.8, 32, 40)


# ---- ground props, chains and the ward's edges
def chain(x, y):
    """Links seen from the front, with room between them for the links of the crossed strip."""
    u = x % 16
    if u >= 11:
        return ("iron", 1) if 2 <= y <= 4 and u in (11, 15) else None
    if y in (0, 6) and 1 < u < 9 or u in (0, 1, 9, 10) and 0 < y < 6 or y in (1, 5) and 0 < u < 10:
        return ("copper", 1) if u < 3 and y > 3 else ("iron", 2 if y < 3 else 1)
    return None


def grate(x, y):
    """Iron bars. Holes between them."""
    if x % 8 < 3 or y % 16 < 3:
        return ("copper", 0.9) if rust(x, y) > 0.7 else ("iron", 2 if x % 8 == 0 or y % 16 == 0 else 1)
    return None


def spout(x, y):
    """The pump's iron nose, once round over y. The hand and the water have worn its top bright."""
    if y < 4 or y == 31:
        return "cloth", 2.2 + g2(x, y) * 1.1
    if y < 7 or y > 28:
        return "iron", 2
    return ("copper", 0.8) if rust(x, y) > 0.66 else ("iron", 1.7 - (y > 14) * 0.8)


def refuse(x, y):
    """Rot, rags, straw and peel in flat patches."""
    k = noise_r(x // 2 * 2, y // 2 * 2)
    if k > 0.7:
        return "copper", 1.2 + g2(x, y)
    if k < 0.26:
        return "cloth", 1 + g2(x, y)
    if 0.44 < k < 0.5:
        return "moss", 3
    return "wood", 0.6 + k * 2


noise_r = noise("refuse", 8, 8, 64, 48)
paint("chain", 64, 7, chain)
paint("worn", 32, 8, lambda x, y: ("cloth", 2.1 + g2(x, y) * 1.2))
paint("grate", 32, 32, grate)
paint("spout", 32, 32, spout)
paint("refuse", 64, 48, refuse)
paint("ash", 48, 32, lambda x, y: ("wood", 0) if g2(x, y) > 0.86 else ("plaster", 0) if g(x // 2 * 2, y // 2 * 2) > 0.5 else ("wood", 1))
paint("coal", 32, 32, lambda x, y: ("cobble", 3) if g2(x, y) > 0.8 else ("stone", (g(x // 3 * 3, y // 3 * 3) - 0.3) * 2.2))
paint("brick", 32, 32, lambda x, y: ("brick", 0) if y % 6 == 5 or (x + y // 6 * 5) % 11 == 10 else ("brick", 1.2 + ((x + y // 6 * 5) // 11 * 3 + y // 6 * 2) % 4 * 0.6 + g2(x, y) * 0.8))
paint("bottle", 16, 16, lambda x, y: ("plaster", 3) if x in (4, 5) and 3 < y < 11 else ("moss", 3.4 - y * 0.08 - (x > 10) * 1.2))
paint("tin", 32, 16, lambda x, y: ("cloth", 2 + g2(x, y)) if 18 < x < 28 and 3 < y < 12 else (("iron", 0) if 17 < x < 29 and 2 < y < 13 else (("copper", 1) if rust(x * 2, y) > 0.74 else ("stone", 3.2 + (g2(x, y) - 0.5) * 1.6))))
paint("muck", 32, 32, lambda x, y: ("moss", 1 + g(x, y // 2 * 2) * 2.4) if g(x, y) > 0.4 else ("stone", 1.4))


def flame(x, y):
    """A lantern pane: a yellow flame on orange."""
    d = abs(x - 3.5) * 1.1 + abs(y - 5.2) * 0.62
    return "lamp", 2 if d < 1.7 else (1 if d < 3.2 else 0)


paint("flame", 8, 8, flame)
paint("dark", 8, 8, lambda x, y: ("stone", 0))
# Old boards that the weather has turned grey.
for name, base in (("grey_a", 2.7), ("grey_b", 1.8)):
    timber(name, base, tones=[("wood", 0), ("stone", 2), ("cloth", 0), ("plaster", 0), ("plaster", 1)])

img.save(HERE / "atlas.png")
(HERE / "regions.json").write_text(json.dumps(REGIONS), encoding="utf-8")
allowed = {c + (255,) for r in R.values() for c in r} | {(0, 0, 0, 0)}
used = {c for _, c in img.getcolors(9999)}
print(len(REGIONS), "regions, bottom", shelf[1] + shelf[2], "| colours off the list:", len(used - allowed))
bg = Image.new("RGB", (1024, 1024), (70, 0, 70)); big = img.resize((1024, 1024), 0); bg.paste(big, (0, 0), big); bg.save(HERE / "atlas_view.png")
