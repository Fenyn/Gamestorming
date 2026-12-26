"""Paint for the models of the Freeplay rooms: atlas.png and regions.json. 64 pixels to a metre, locked ramps."""
import json, math, random
from pathlib import Path
from PIL import Image
import land_regions
HERE = Path(__file__).parent
DEEP = HERE.parent / "sewer_details"
R = {"crypt": "232b2d 3b4749 566362 6a7f7f 879c99 a5b5b2", "stone": "20272a 313b3f 465256 5d6a6d 748082", "moss": "141f19 1d3025 2a4432 3c5b40 55724a",
     "dead": "2a2218 43371f 5f4f2c 7d6b40", "iron": "17191d 272b31 3a4047 535b62 727b80", "rust": "2c1a14 48291c 6a3d26 8a5633", "wood": "1f1613 33241c 4a3527 644a35 7f6147",
     "soot": "060607 0e0e10 1a1a1c", "ash": "4a4a4b 6a6967 8c8a85 aaa79f", "wet": "0f1617 172122 222f30", "tide": "5d6d60 7e8c78 a3ab93", "clay": "2f1f1b 4d3229 6e4a3a 8d6550 a88468",
     "gold": "4f3a1c 7d5f2a ad8a3f d6b869", "blue": "17202f 24344b 35506e", "red": "331519 54202a 7a3037", "leaf": "17261b 274130 3c5d3f 5b7d50", "earth": "19130f 2a1f18 3e2e23 543f30",
     "void": "050506 0b0b0d", "cloth": "3a322c 5a4e43 7b6d5d 9a8b77", "bone": "6b6552 938b72 b9b196", "reed": "3b3026 5d5148 7e7668 9a8d6a b5a87e", "ice": "3f6470 5f8b96 85b4b4 aad3d5 d3ebec", "deep": "0b171c 10232b 18333d", "slate": "1f2629 2e383b 414d50 5a686a",
     "drab": "4a4136 6b5f4d 8a7a60", "fish": "3a4a50 5f747a 93a7a8 c4d0cc", "snow": "98c8cb b7dcdd d8eeef eef8f8",
     "linen": "6f6654 95896f b8ac8e d2c8ad", "sand": "6b4f33 8d6a43 ad8858 c9a672", "bark": "1c1815 2f2822 463b30 5e5040", "leather": "2a1a12 45291a 64402a 805a3c", "salt": "8f9490 b4b8b2 d3d6cf e8e9e3",
     "dye": "4a1c1c 78302a a04a38 bc6a4c", "paintblue": "1f3d5c 2f5f86 4b86ad"}
R = {k: [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in v.split()] for k, v in R.items()}
W, H = 512, 1024
img = Image.new("RGBA", (W, H)); px = img.load(); REG = {}; shelf = [0, 0, 0]

def room(name, w, h):
    if shelf[0] + w > W: shelf[0], shelf[1], shelf[2] = 0, shelf[1] + shelf[2], 0
    at = shelf[0], shelf[1]; REG[name] = [*at, w, h]; shelf[0] += w; shelf[2] = max(shelf[2], h)
    assert at[1] + h <= H, name
    return at

def paint(name, w, h, f):
    ox, oy = room(name, w, h)
    for y in range(h):
        for x in range(w):
            g = f(x, y)
            if g is not None:
                r = R[g[0]]; px[ox + x, oy + y] = r[max(0, min(len(r) - 1, int(g[1])))] + (int(255 * (g[2] if len(g) > 2 else 1)),)

def noise(seed, cell, w=128, h=128):
    rnd = random.Random(str(seed)); nx, ny = w // cell, h // cell
    g = [[rnd.random() for _ in range(nx)] for _ in range(ny)]
    def at(x, y):
        fx, fy = (x % w) / cell, (y % h) / cell; i, j = int(fx), int(fy); u, v = fx - i, fy - j
        a, b, c, d = g[j % ny][i % nx], g[j % ny][(i + 1) % nx], g[(j + 1) % ny][i % nx], g[(j + 1) % ny][(i + 1) % nx]
        return (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v
    return at
n2, n4, n8, n16 = (noise(str(c), c) for c in (2, 4, 8, 16))

def stone(ramp, lift=0.0):
    return lambda x, y: (ramp, 1.4 + lift + n8(x, y) * 1.7 + n2(x, y) * 0.8 - (n4(x + 31, y + 7) > 0.84) * 1.3)
paint("crypt", 96, 64, stone("crypt")); paint("crypt_dark", 64, 64, stone("crypt", -1.2)); paint("crypt_pale", 64, 32, stone("crypt", 0.9))
paint("stone", 96, 48, stone("stone", -0.3)); paint("iron", 64, 32, lambda x, y: ("iron", 1 + n8(x, y) * 2 + (n2(x, y) > .8)) if n4(x + 9, y) < .74 else ("rust", 1 + n4(x, y) * 2))
paint("rust", 64, 32, lambda x, y: ("rust", n8(x, y) * 2.4 + n2(x, y))); paint("wood", 96, 32, lambda x, y: ("wood", .8 + n8(x // 3, y * 3) * 2.8 - (y % 8 == 0) * 1.2))
paint("void", 16, 16, lambda x, y: ("void", n4(x, y) * 2)); paint("clay", 64, 32, lambda x, y: ("clay", 1 + n8(x, y) * 2 + n2(x, y) * .8 - (y in (9, 10)) * 1.2))
paint("earth", 96, 64, lambda x, y: ("earth", 0.4 + n8(x, y) * 1.6 + n2(x, y) * 1.3)); paint("cloth", 64, 48, lambda x, y: ("cloth", .8 + n8(x, y) * 1.6 + ((x + y) % 4 == 0) * .5 - (x % 21 < 2) * .9))
paint("runner", 32, 64, lambda x, y: ("gold", 1 + n4(x, y)) if x in (3, 4, 27, 28) else ("red", .4 + n8(x, y) * 2)); paint("leaf", 32, 16, lambda x, y: ("leaf", n4(x, y) * 4))
paint("bone", 32, 16, lambda x, y: ("bone", n4(x, y) * 3)); paint("roll", 48, 32, lambda x, y: ("wood" if x % 16 < 11 else "cloth", 1.2 + n4(x, y) * 1.6 + (x % 16 < 11) * .4))

def gauge(x, y):
    """The upright of the water gauge, 26 x 112: a notch every 8 px, a longer one every 32, and three tide lines."""
    s = 2.6 + n8(x, y) * 1.2 + n2(x, y) * .6
    if (y % 8 == 4 and 3 <= x < (15 if y % 32 == 4 else 9)): return "soot", 1
    if (y - 1) % 8 == 4 and 3 <= x < (15 if (y - 1) % 32 == 4 else 9): return "stone", 4
    for k, (line, a) in enumerate(((48, 2), (66, 2), (90, 1))):
        if abs(y - line - (n8(x * 3, k * 20) - .5) * 5) < 1.3: return "tide", a - (n4(x, y) > .6)
    if y > 66: s -= 1.1
    if y > 90: return ("moss", 1 + n4(x, y) * 2.6) if n4(x + 7, y) + (y - 90) / 40 > .62 else ("stone", s - .6)
    # Bundles of five in the right half, old hands above and newer below.
    for gy in (16, 28, 40, 58, 78):
        tx, ty = x - 16, y - gy
        if 0 <= ty < 7 and tx in (0, 2, 4, 6) and (gy != 78 or tx < 3): return "tide", 2
        if 0 <= ty < 7 and gy != 78 and abs(tx - ty) < .6: return "tide", 2
    return "stone", s
paint("gauge", 26, 112, gauge)

def crest(x, y):
    """A shield, 48 x 56: a key upright between two lilies, on a halved field."""
    cx = abs(x - 23.5); edge = 21 if y < 26 else 21 * math.sqrt(max(0, 1 - ((y - 26) / 29) ** 2))
    if cx > edge: return None
    if cx > edge - 2.5 or y < 3: return "gold", 2 + n4(x, y) * 1.4 - (y > 40)
    key = (abs(math.hypot(x - 23.5, y - 15) - 5) < 1.7) or (cx < 1.6 and 19 < y < 44) or (23 < x < 30 and y in (36, 37, 41, 42))
    if key: return "gold", 2.2 + n2(x, y)
    for lx in (11, 36):
        if (abs(x - lx) < 1.2 and 21 < y < 33) or (abs(abs(x - lx) - (30 - y) * .45) < 1 and 22 < y < 30) or (abs(x - lx) < 4 and y == 30): return "bone", 2
    return ("blue" if x < 24 else "red"), .7 + n8(x, y) * 1.4
paint("crest", 48, 56, crest)

def plaque(x, y):
    """The name plate, 64 x 26: carved marks too worn to read."""
    if x in (0, 63) or y in (0, 25): return "gold", 0
    if x in (1, 62) or y in (1, 24): return "gold", 2
    rows = {6: (16, 48), 7: (16, 48), 8: (16, 48), 9: (16, 48), 14: (8, 56), 15: (8, 56), 16: (8, 56), 19: (12, 50), 20: (12, 50), 21: (12, 50)}
    if y in rows and rows[y][0] <= x < rows[y][1] and x % 5 != 0 and n2(x * 7, y * 5) > .42: return "soot", 1
    return "gold", 1 + n8(x, y) * 1.4
paint("plaque", 64, 26, plaque)

def scratched(x, y):
    """The inner face of a coffin lid, 96 x 44, clawed from below."""
    rnd = [(12, 8, 30, .5), (17, 7, 33, .55), (22, 9, 34, .5), (27, 8, 31, .45), (44, 14, 38, -.3), (49, 12, 40, -.25), (54, 13, 39, -.3), (70, 6, 26, .2), (75, 5, 29, .25), (80, 7, 27, .2)]
    for x0, a, b, s in rnd:
        if a < y < b and abs(x - x0 - (y - a) * s - (n4(x0, y) - .5) * 2) < 1.1: return "crypt", 5
        if a < y < b and abs(x - x0 - 1.6 - (y - a) * s) < .8: return "soot", 1
    return "crypt", 1.1 + n8(x, y) * 1.4 + n2(x, y) * .6
paint("scratched", 96, 44, scratched)
def cracked(x, y):
    """A column shaft face, 64 x 64, with a crack that climbs and forks."""
    mid = 30 + math.sin(y / 7) * 5 + (n4(3, y) - .5) * 9
    if abs(x - mid) < 1.6 - y / 90 or (y < 30 and abs(x - mid - (30 - y) * .7) < 1): return "soot", 0
    if 0 < x - mid < 3.4: return "crypt", 5
    return "crypt", 1.7 + n8(x, y) * 1.7 + n2(x, y) * .7
paint("cracked", 64, 64, cracked)

# Marks drawn with their alpha.
def moss(seed, w, h, along):
    """Ragged growth. along: it hugs the top edge (a joint or a kerb) and frays downward."""
    def f(x, y):
        a, b = x + seed * 17, y + seed * 29
        if along:
            deep = h * (.18 + .75 * n8(a, seed) * n16(a + 9, seed + 40) * 2)
            v = 1 - y / max(1, deep) + (n4(a, b) - .5) * .9; end = min(1, x / 7, (w - 1 - x) / 7); v = min(v, v * end + (end - 1) * .4)
        else:
            r = math.hypot((x - w / 2) / (w / 2), (y - h / 2) / (h / 2)); v = .55 - r + (n8(a, b) - .5) * 1.7 + (n4(a, b) - .5) * 1.3
        if v < .12 or n2(a, b) > (.93 if along else .72): return None
        return "moss", .5 + v * 2.2 + n2(a, b) * 1.3 + (n4(a + 40, b) > .8), .55 if v < .28 else .85
    return f
for i in range(3): paint(f"moss_edge_{i}", 128, 22, moss(i + 1, 128, 22, True))
for i in range(2): paint(f"moss_patch_{i}", 56, 48, moss(i + 5, 56, 48, False))
def stain(seed, ramp, w, h):
    def f(x, y):
        c = n8(x + seed * 13, seed * 7) * .8 + n4(x + seed * 13, 50) * .35; long = h * (.25 + c * .75)
        v = (1 - y / long) * min(1, x / 6, (w - 1 - x) / 6)
        return None if v <= .06 else (ramp, 1 + n4(x, y // 3) * 1.6, round(min(.62, v * .9 + .12) * 5) / 5 * .85)
    return f
paint("stain_a", 64, 96, stain(1, "wet", 64, 96)); paint("stain_b", 64, 96, stain(2, "moss", 64, 96)); paint("rust_run", 24, 64, stain(3, "rust", 24, 64))
paint("tideline", 128, 12, lambda x, y: None if abs(y - 5 - (n8(x, 3) - .5) * 6) > 1 + n4(x, 9) * 1.4 or n4(x, y) > .8 else ("tide", n2(x, y) * 2, .5))
def scorch(x, y):
    r = math.hypot(x - 32, (y - 28) * 1.1) / 31; ray = .5 + .5 * math.sin(math.atan2(y - 28, x - 32) * 11 + n8(x, y) * 4); v = 1 - r - ray * .22 + (n4(x, y) - .5) * .4
    return None if v < .1 else ("ash" if v < .2 and n2(x, y) > .75 else "soot", n2(x, y) * 2, min(.85, round((v + .18) * 5) / 5))
paint("scorch", 64, 56, scorch)
def crack(seed):
    pts = []; rnd = random.Random(seed)
    for _ in range(3):
        x, y, a = 32, 32, rnd.random() * 6.3
        for k in range(rnd.randrange(22, 36)): x += math.cos(a); y += math.sin(a); a += rnd.gauss(0, .3); pts.append((int(x), int(y), k))
    s = {(x, y): k for x, y, k in pts}
    return lambda x, y: ("soot", 0, .85) if (x, y) in s else (("crypt", 4, .35) if (x - 1, y - 1) in s else None)
for i in range(2): paint(f"crack_{i}", 64, 64, crack(i + 4))
def gap(x, y):
    """A lifted slab's bed, 60 x 60: earth and standing water with a hard shaded edge."""
    if not (3 + n8(x, 1) * 4 < y < 57 - n8(x, 60) * 5 and 3 + n8(1, y) * 4 < x < 57 - n8(60, y) * 5): return None
    if y < 9 + n8(x, 1) * 4 or x < 8 + n8(1, y) * 4: return "void", 1
    return ("wet", 1 + n4(x, y) * 2) if n8(x + 9, y) * .6 + n4(x, y) * .4 > .52 else ("earth", .3 + n8(x, y) * 1.8 + n2(x, y))
paint("gap", 60, 60, gap)
def gap_dry(x, y):
    g = gap(x, y)
    return None if g is None else g if g[0] == "void" else ("earth", .4 + n8(x, y) * 1.8 + n2(x, y) * 1.2) if n4(x + 5, y) < .8 else ("crypt", 1 + n2(x, y))
paint("gap_dry", 60, 60, gap_dry)
def dust(x, y):
    """Grave dust dragged along x, 128 x 40, thick at the start."""
    mid = 1 - abs(y - 20 - (n16(x, 4) - .5) * 14) / (7 + n8(x, 70) * 9); v = mid * (1.05 - x / 190) + (n4(x, y) - .5) * .8
    return None if v < .16 else ("ash", n4(x, y) * 3, .38 if v < .4 else .7)
paint("dust", 128, 40, dust)
def ash(x, y):
    v = .8 - math.hypot((x - 24) / 24, (y - 18) / 18) + (n4(x, y) - .5) * .8
    return None if v < .1 else ("ash", 1 + v * 2 + n2(x, y), .5 if v < .3 else .9)
paint("ash", 48, 36, ash)
# Reeds, ice, the dig and the rock door.
paint("reed", 64, 48, lambda x, y: ("reed", .5 + n8(x // 3 * 7, y // 4) * 3 + (x % 4 == 0) * -.9 + n2(x, y) * .7)); paint("slate", 64, 48, lambda x, y: ("slate", 1 + n8(x, y) * 1.8 - (y % 12 == 0) * 1.5 - ((x + y // 12 * 9) % 18 == 0) * 1.5))
paint("snow", 64, 32, lambda x, y: ("snow", 1.6 + n8(x, y) * 1.6)); paint("fish", 32, 16, lambda x, y: ("fish", 3 - y / 6 + n2(x, y))); paint("rock", 96, 64, lambda x, y: ("stone", .9 + n8(x, y) * 2.2 + n16(x, y) * .8 + n2(x, y) * .7))
def ice_hole(x, y):
    """A hole sawn through the ice, 60 x 56: broken white rim, dark water, a skin of new ice."""
    r = math.hypot((x - 30) / 29, (y - 28) / 27) + (n8(x, y) - .5) * .22
    if r > 1: return None
    if r > .86: return "snow", 1 + n4(x, y) * 2.5, .75
    if r > .74: return "ice", 1 + n4(x, y) * 2 + (y > 28) * 1.2
    return ("ice", 0, .9) if n4(x + 8, y) > .8 else ("deep", n8(x, y) * 2.4)
paint("ice_hole", 60, 56, ice_hole)
def ice_crack(seed):
    """White cracks through ice, 128 x 128."""
    rnd = random.Random(seed); hit = {}
    for arm in range(5):
        x, y, a = 64, 64, arm * 1.26 + rnd.random()
        for k in range(rnd.randrange(44, 74)):
            x += math.cos(a); y += math.sin(a); a += rnd.gauss(0, .16)
            if rnd.random() < .05: a += rnd.choice((-.6, .6))
            hit[(int(x), int(y))] = k
    def f(x, y):
        k = hit.get((x, y))
        if k is not None: return "snow", 3, .9 if k < 46 else .6
        return ("ice", 0, .5) if (x, y - 1) in hit else None
    return f
for i in range(2): paint(f"ice_crack_{i}", 128, 128, ice_crack(i + 11))
def dug(x, y):
    """A trench bed, 160 x 80: cut earth with a dark north edge. Old paving shows along the middle, worn by two wheels."""
    e = min(x, 159 - x, y, 79 - y) - n8(x, y) * 5
    if e < 0: return None
    if y < 12 + n8(x, 3) * 4: return "earth", .2 + n2(x, y) * .6
    if y > 72 - n8(x, 30) * 4: return "earth", 2.4 + n2(x, y)
    if 20 < y < 64 and 10 < x < 150 and n16(x, y) < .8:
        row = (y - 20) // 11; col = (x + row * 9) % 20
        if (y - 20) % 11 == 0 or col == 0: return "earth", .3 + n2(x, y)
        rut = min(abs(y - 31), abs(y - 53)) < 3
        return "drab" if rut else "stone", (.4 if rut else 1.8) + n8(x + row * 40, y) * 1.5 + n2(x, y) * .6
    return "earth", .8 + n8(x, y) * 1.5 + n2(x, y) * 1.2
paint("dug", 160, 80, dug)
deep, src = json.loads((DEEP / "deep_regions.json").read_text()), Image.open(DEEP / "deep_atlas.png").convert("RGBA")
for n in ("rope", "roots", "sawn"):
    x, y, w, h = deep[n]; img.paste(src.crop((x, y, x + w, y + h)), room(n, w, h))
paint("dead", 32, 40, lambda x, y: None if abs(x % 8 - 3.5 - math.sin(y / 7 + x // 8 * 2)) > (3 - y / 40 * 2.3) * (.6 + .5 * n4(x // 8 * 13, y)) else ("dead", .4 + n4(x, y // 3) * 2.8))
paint("soil", 96, 64, lambda x, y: ("earth", 3) if n2(x + 5, y + 3) > .8 else ("drab", n8(x, y) * 1.5 + n2(x, y) * 1.1 - .2))
land_regions.paint_all(paint, n2, n4, n8, n16)
img.save(HERE / "atlas.png"); (HERE / "regions.json").write_text(json.dumps(REG))
allowed = {c for v in R.values() for c in v}; new = [k for k in REG if k not in ("rope", "roots", "sawn")]
bad = sum(1 for k in new for y in range(REG[k][3]) for x in range(REG[k][2]) if (p := px[REG[k][0] + x, REG[k][1] + y])[3] and p[:3] not in allowed)
print(len(REG), "regions; off-palette pixels:", bad, "; shelf", shelf)
v = Image.new("RGB", (W, H), (60, 66, 72)); v.paste(img, (0, 0), img); v.resize((1024, 2048), 0).save("G:/ug_room_life/atlas_view.png")
