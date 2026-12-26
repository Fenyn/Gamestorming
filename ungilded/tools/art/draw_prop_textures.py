"""Paint assets/models/props/props_atlas.png for the chest and ladder props.

Every pixel comes from prop_layout.PALETTE (index 0 transparent). Regions and texel scale
come from prop_layout.REGIONS. Grain uses a fixed seed, so a rerun gives the same image.
The script checks every output pixel against the palette and exits 1 on a miss.

    python tools/art/draw_prop_textures.py [--preview out.png]
"""
import random
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import prop_layout as L  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "models" / "props" / "props_atlas.png"


def rgb(name):
    h = L.PALETTE[name].lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


class Region:
    def __init__(self, img, name):
        self.img = img
        self.x, self.y, self.w, self.h = L.REGIONS[name]

    def put(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.img.putpixel((self.x + x, self.y + y), rgb(c))

    def fill(self, c, x0=0, y0=0, x1=None, y1=None):
        for y in range(y0, self.h if y1 is None else y1):
            for x in range(x0, self.w if x1 is None else x1):
                self.put(x, y, c)

    def row(self, y, c):
        self.fill(c, 0, y, None, y + 1)

    def col(self, x, c, y0=0, y1=None):
        self.fill(c, x, y0, x + 1, y1)


def plank(r, y0, y1, rng, x0=0, x1=None):
    """A horizontal board: lit top row, W2 body with W1 grain dashes, W1 lower row."""
    x1 = r.w if x1 is None else x1
    r.fill("W2", x0, y0, x1, y1)
    r.fill("W3", x0, y0, x1, y0 + 1)
    if y1 - y0 >= 3:
        r.fill("W1", x0, y1 - 1, x1, y1)
    for y in range(y0 + 1, y1 - 1):
        x = x0 + rng.randrange(0, 4)
        while x < x1:
            run = rng.randrange(3, 9)
            if rng.random() < 0.55:
                r.fill("W1", x, y, min(x + run, x1), y + 1)
            x += run + rng.randrange(2, 7)
    if y1 - y0 >= 5 and rng.random() < 0.7:
        kx, ky = rng.randrange(x0 + 6, x1 - 6), rng.randrange(y0 + 1, y1 - 2)
        r.put(kx, ky, "W0")
        r.put(kx + 1, ky, "W1")
        r.put(kx - 1, ky, "W1")


def iron_cap(r, x0, y0, y1, flip, rivets):
    """A vertical iron corner strip 3 px wide with a shadow line onto the wood."""
    cols = ["I3", "I2", "I1", "D"]
    for i, c in enumerate(cols):
        x = r.w - 1 - (x0 + i) if flip else x0 + i
        r.col(x, c, y0, y1)
    for y in rivets:
        x = r.w - 2 if flip else 1
        r.put(x, y, "H")
        r.put(x, y + 1, "I0")


def body_face(r, rng):
    r.fill("W2")
    seps = [0, 8, 15, r.h - 1]
    r.row(0, "D")
    plank(r, 1, 8, rng)
    r.row(8, "D")
    plank(r, 9, 15, rng)
    r.row(15, "D")
    plank(r, 16, r.h - 1, rng)
    r.row(r.h - 1, "W0")
    del seps
    iron_cap(r, 0, 1, r.h, False, [3, 11, 18])
    iron_cap(r, 0, 1, r.h, True, [3, 11, 18])


def lid(r, rng):
    b = L.LID_ROWS  # front bottom, front top, top front edge, top back edge, back top, back bottom
    plank(r, 0, b[1], rng)
    r.row(0, "D")                       # lid line: underside edge of the front board
    plank(r, b[1], b[2], rng)
    mid = (b[2] + b[3]) // 2
    plank(r, b[2], mid, rng)
    r.row(mid, "D")
    plank(r, mid + 1, b[3], rng)
    plank(r, b[3], b[4], rng)
    plank(r, b[4], b[5], rng)
    r.row(b[5] - 1, "D")                # back underside edge
    for y in (b[1], b[2], b[3], b[4]):  # fold seams: dark gap, lit board edge below it
        r.row(y, "W0")
    caps = [b[0] + 2, b[2] + 2, mid - 3, mid + 3, b[3] + 2, b[5] - 4]
    iron_cap(r, 0, 0, r.h, False, caps)
    iron_cap(r, 0, 0, r.h, True, caps)


def lid_cap(r):
    """Iron end plate of the lid, mapped flat in (z, y): row 0 is the lid top."""
    r.fill("I2")
    r.row(0, "I3")
    r.col(0, "I1")
    r.col(r.w - 1, "I1")
    r.row(r.h - 1, "I0")
    for x, y in ((3, 7), (r.w - 4, 7), (r.w // 2, 3), (r.w // 2 - 6, 5), (r.w // 2 + 6, 5)):
        r.put(x, y, "H")
        r.put(x, y + 1, "I0")


def band(r, side):
    if side:
        r.col(0, "I1")
        r.col(1, "I0")
        return
    r.col(0, "I3")
    r.col(1, "I2")
    r.col(2, "I2")
    r.col(3, "I1")
    r.row(0, "I0")
    for y in range(4, r.h - 2, 9):
        r.put(1, y, "H")
        r.put(2, y, "I3")
        r.put(1, y + 1, "I0")
        r.put(2, y + 1, "I0")


def clasp(r, edge):
    if edge:
        r.col(0, "I1")
        r.col(1, "I0")
        return
    r.fill("I2")
    r.col(0, "I3")
    r.row(0, "I3")
    r.col(r.w - 1, "I0")
    r.row(r.h - 1, "I0")
    seam = round((L.CLASP_Y[1] - L.BODY_H) * L.PPM)
    r.row(seam, "I0")
    r.put(1, seam + 1, "I3")
    r.put(2, seam + 2, "D")
    r.put(2, seam + 3, "D")
    r.put(2, 1, "H")
    r.put(2, 2, "I0")


def rail(r, rng, face):
    shade = {"rail_front": ["W3", "W2", "W2", "W1"], "rail_back": ["W2", "W1", "W1", "W0"],
             "rail_outer": ["W2", "W2", "W1", "W1"], "rail_inner": ["W3", "W2", "W1", "W1"]}[face]
    for x, c in enumerate(shade):
        r.col(x, c)
    for x in (1, 2):
        y = rng.randrange(0, 6)
        while y < r.h:
            run = rng.randrange(4, 14)
            if rng.random() < 0.5:
                r.fill("W1" if shade[x] != "W1" else "W0", x, y, x + 1, min(y + run, r.h))
            y += run + rng.randrange(3, 10)
    r.row(0, "W0")
    for centre in L.RUNG_ROWS:
        c = round(centre)
        r.row(c - 3, "D")
        for i, y in enumerate(range(c - 2, c + 2)):  # diagonal wraps, two texels per turn
            for x in range(r.w):
                k = (x + i) % 4
                r.put(x, y, "H" if k < 2 else "W3" if k == 2 else "W1")
        r.row(c + 2, "D")


def rail_top(r):
    r.fill("W1")
    r.put(1, 1, "W0")
    r.put(2, 2, "W0")


def rung(r, rng, face):
    base = {"rung_top": "W3", "rung_front": "W2", "rung_bottom": "W1", "rung_back": "W1"}[face]
    r.fill(base)
    grain = "W2" if base in ("W3", "W1") else "W1"
    for y in range(r.h):
        x = rng.randrange(0, 5)
        while x < r.w:
            run = rng.randrange(3, 8)
            if rng.random() < 0.5:
                r.fill(grain, x, y, min(x + run, r.w), y + 1)
            x += run + rng.randrange(2, 6)
    if face == "rung_front":
        r.row(0, "W3")


def draw_chest_inside(img, rng):
    """Bare boards in shade, the lid's lighter than the body's, and the lit sawn edge of the rim."""
    for name, lit, dim in (("in_wide", 0.6, 0.25), ("in_side", 0.12, 0.0)):
        r = Region(img, name)
        r.fill("W0")
        for y in range(0, r.h, 8):
            r.row(y, "D")
            for yy in range(y + 1, min(y + 8, r.h)):
                x = rng.randrange(0, 6)
                while x < r.w:
                    run = rng.randrange(4, 11)
                    if rng.random() < (lit if yy < y + 4 else dim):
                        r.fill("W1", x, yy, min(x + run, r.w), yy + 1)
                    x += run + rng.randrange(3, 9)
    rim = Region(img, "rim")
    rim.fill("W2")
    rim.row(0, "W3")
    rim.row(rim.h - 1, "W1")


def draw():
    img = Image.new("RGBA", L.ATLAS_SIZE, (0, 0, 0, 0))
    rng = random.Random(7)
    body_face(Region(img, "body_front"), rng)
    body_face(Region(img, "body_side"), rng)
    lid(Region(img, "lid"), rng)
    lid_cap(Region(img, "lid_cap"))
    band(Region(img, "band"), False)
    band(Region(img, "band_side"), True)
    clasp(Region(img, "clasp"), False)
    clasp(Region(img, "clasp_edge"), True)
    for f in ("rail_front", "rail_back", "rail_outer", "rail_inner"):
        rail(Region(img, f), rng, f)
    rail_top(Region(img, "rail_top"))
    for f in ("rung_top", "rung_front", "rung_bottom", "rung_back"):
        rung(Region(img, f), rng, f)
    draw_chest_inside(img, random.Random(23))
    draw_batch2(img, random.Random(11))  # own seed: batch 1 regions stay texel for texel
    return img


# --- batch 2: iron, brass, coals and stone --------------------------------------------

def speckle(r, rng, colours, x0=0, y0=0, x1=None, y1=None):
    """Scatter single texels: colours is [(name, chance)]."""
    for y in range(y0, r.h if y1 is None else y1):
        for x in range(x0, r.w if x1 is None else x1):
            roll = rng.random()
            for c, chance in colours:
                if roll < chance:
                    r.put(x, y, c)
                    break
                roll -= chance


def stone_blocks(r, rng, course, tones, x0=0, y0=0, x1=None, y1=None, min_len=9, max_len=20):
    """Courses of dressed blocks. tones = (light edge, body, low edge, mortar)."""
    hi, body, lo, mortar = tones
    x1 = r.w if x1 is None else x1
    y1 = r.h if y1 is None else y1
    for cy in range(y0, y1, course):
        ce = min(cy + course, y1)
        r.fill(mortar, x0, cy, x1, cy + 1)
        x = x0 - rng.randrange(0, min_len)
        while x < x1:
            ln = rng.randrange(min_len, max_len)
            bx0, bx1 = max(x, x0), min(x + ln, x1)
            if bx1 - bx0 >= 2:
                r.fill(body, bx0, cy + 1, bx1, ce)
                r.fill(hi, bx0, cy + 1, bx1, cy + 2)
                r.fill(lo, bx0, ce - 1, bx1, ce)
                speckle(r, rng, [(lo, 0.05), (hi, 0.02)], bx0, cy + 2, bx1, ce - 1)
            if x + ln < x1:
                r.fill(mortar, x + ln, cy, x + ln + 1, ce)
            x += ln + 1


def plate(r, rivets):
    r.fill("I2")
    r.row(0, "I3")
    r.col(0, "I3")
    r.row(r.h - 1, "I0")
    r.col(r.w - 1, "I0")
    for x, y in rivets:
        r.put(x, y, "H")
        r.put(x, y + 1, "I0")


def arch_face(r, rng):
    import math
    stone = ("S2", "S1", "S0", "D")
    stone_blocks(r, rng, 13, stone)
    ppm = L.PPM
    spring = (L.ARCH_H - L.ARCH_SPRING) * ppm
    jamb = (L.ARCH_W - L.ARCH_OPEN_W) / 2 * ppm
    cx, cy = L.ARCH_W / 2 * ppm, spring
    r_in, r_out = L.ARCH_OPEN_W / 2 * ppm, L.ARCH_W / 2 * ppm
    # jambs: tall and short stones in turn, a joint every course
    for side in (0, 1):
        jx0 = 0 if side == 0 else round(r.w - jamb)
        jx1 = round(jamb) if side == 0 else r.w
        y, tall = r.h, True
        while y > spring:
            top = max(round(spring), y - (14 if tall else 10))
            r.fill("S1", jx0, top, jx1, y)
            r.fill("S2", jx0, top, jx1, top + 1)
            r.fill("S0", jx0, y - 1, jx1, y)
            r.fill("D", jx0, top, jx1, top + 1) if top > round(spring) else None
            speckle(r, rng, [("S0", 0.05), ("S2", 0.03)], jx0, top + 1, jx1, y - 1)
            inner = jx1 - 1 if side == 0 else jx0
            r.col(inner, "S2" if side == 0 else "S0", top, y)
            y, tall = top, not tall
    # voussoirs: nine stones round the arch, the middle one the keystone
    count = 9
    for py in range(0, round(spring) + 1):
        for pxl in range(r.w):
            dx, dy = pxl + 0.5 - cx, cy - (py + 0.5)
            if dy < -0.5:
                continue
            d = math.hypot(dx, dy)
            if d < r_in:
                r.put(pxl, py, "D")
                continue
            if d > r_out + 0.3:
                continue
            ang = math.degrees(math.atan2(max(dy, 0.0), dx))
            k = min(count - 1, int(ang / (180.0 / count)))
            edge = min(ang - k * 180.0 / count, (k + 1) * 180.0 / count - ang) / 180.0 * math.pi * d
            if edge < 0.6 or d < r_in + 0.8 or d > r_out - 0.5:
                c = "D"
            elif k == count // 2:
                c = "H" if d > r_out - 2 else "S2"
            else:
                c = "S2" if d > r_out - 3 else "S1"
            r.put(pxl, py, c)
    # the opening between the jambs is never seen; fill it dark
    r.fill("D", round(jamb), round(spring), round(r.w - jamb), r.h)


def outlet_face(r, rng):
    import math
    stone_blocks(r, rng, 11, ("S2", "S1", "S0", "D"), min_len=8, max_len=14)
    c = r.w / 2
    a_out = (L.OUTLET_PIPE[0] + 0.035) * L.PPM   # collar stones just past the flange
    for y in range(r.h):
        for x in range(r.w):
            dx, dy = x + 0.5 - c, y + 0.5 - c
            d = math.hypot(dx, dy)
            if d < L.OUTLET_PIPE[0] * L.PPM:
                r.put(x, y, "D")
            elif d < a_out:
                ang = (math.degrees(math.atan2(dy, dx)) + 360) % 360
                near = min(ang % 45, 45 - ang % 45) / 180 * math.pi * d
                r.put(x, y, "D" if near < 0.6 or d > a_out - 0.8 else ("S2" if dy < 0 else "S1"))
    r.row(0, "S2")
    r.col(0, "S2")
    r.row(r.h - 1, "S0")
    r.col(r.w - 1, "S0")


def draw_batch2(img, rng):
    iron = Region(img, "sw_iron")
    iron.fill("I2")
    speckle(iron, rng, [("I1", 0.06), ("I3", 0.025)])
    for y in range(3, iron.h, 7):
        x = rng.randrange(0, 10)
        iron.fill("I1", x, y, min(x + rng.randrange(4, 10), iron.w), y + 1)
    dark = Region(img, "sw_iron_dark")
    dark.fill("I0")
    speckle(dark, rng, [("I1", 0.1), ("D", 0.05)])
    brass = Region(img, "sw_brass")
    brass.fill("B1", 0, 0, None, brass.h // 2)
    brass.fill("B0", 0, brass.h // 2)
    brass.put(1, 1, "H")
    brass.put(2, 1, "H")
    brass.put(1, 2, "H")
    coals = Region(img, "sw_coals")
    coals.fill("D")
    for _ in range(40):
        x, y = rng.randrange(coals.w), rng.randrange(coals.h)
        coals.fill("I0", x, y, x + 2, y + 2)
    speckle(coals, rng, [("B0", 0.07), ("B1", 0.03), ("H", 0.006)])
    plate(Region(img, "bracket_plate"), [(2, 2), (5, 2), (2, 9), (5, 9)])
    wood = Region(img, "sw_wood")
    wood.fill("W2")
    wood.fill("W3", 0, 0, 1)
    wood.fill("W1", wood.w - 1, 0)
    for y in range(2, wood.h, 5):
        x = rng.randrange(1, wood.w - 2)
        wood.fill("W1", x, y, min(x + rng.randrange(2, 4), wood.w - 1), y + 1)
    lever = Region(img, "lever_plate")
    plate(lever, [(2, 2), (10, 2), (2, 15), (10, 15)])
    lever.fill("I1", 1, 8, lever.w - 1, 9)
    stone_blocks(Region(img, "sw_stone"), rng, 16, ("S2", "S1", "S0", "D"))
    stone_blocks(Region(img, "sw_stone_dark"), rng, 16, ("S1", "S0", "I1", "I0"), max_len=26)
    top = Region(img, "tread_top")
    stone_blocks(top, rng, top.h, ("S2", "S1", "S0", "D"), min_len=14, max_len=22)
    top.row(0, "S2")
    top.row(1, "S2")
    riser = Region(img, "tread_riser")
    riser.fill("S0")
    speckle(riser, rng, [("I1", 0.08), ("S1", 0.03)])
    riser.row(riser.h - 1, "D")
    arch_face(Region(img, "arch_face"), rng)
    outlet_face(Region(img, "outlet_face"), rng)
    # Its own seed, so the other regions keep their texels.
    grate = Region(img, "sw_grate_iron")
    grate.fill("G1")
    speckle(grate, random.Random(24), [("G0", 0.28), ("G2", 0.07)])


def pixels(img):
    flat = getattr(img, "get_flattened_data", None)
    return flat() if flat else img.getdata()


def palette_misses(img):
    allowed = {rgb(n) for n in L.PALETTE}
    misses = {}
    for p in pixels(img):
        if p[3] == 0:
            continue
        if p not in allowed:
            misses[p] = misses.get(p, 0) + 1
    return misses


def check_regions():
    w, h = L.ATLAS_SIZE
    boxes = list(L.REGIONS.items())
    bad = []
    for i, (n, (x, y, rw, rh)) in enumerate(boxes):
        if x < 0 or y < 0 or x + rw > w or y + rh > h:
            bad.append(f"{n} leaves the atlas")
        for m, (x2, y2, w2, h2) in boxes[i + 1:]:
            if x < x2 + w2 and x2 < x + rw and y < y2 + h2 and y2 < y + rh:
                bad.append(f"{n} overlaps {m}")
    return bad


def main():
    bad = check_regions()
    for b in bad:
        print("REGION FAIL:", b)
    img = draw()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.save(OUT)
    misses = palette_misses(img)
    used = len({p for p in pixels(img) if p[3]})
    print(f"wrote {OUT} {img.size}, {used} colours used")
    print("palette check:", "PASS" if not misses else f"FAIL {misses}")
    if "--preview" in sys.argv:
        out = Path(sys.argv[sys.argv.index("--preview") + 1])
        bg = Image.new("RGBA", img.size, (48, 48, 56, 255))
        bg.alpha_composite(img)
        bg.resize((img.width * 6, img.height * 6), Image.NEAREST).save(out)
        print("preview", out)
    sys.exit(1 if misses or bad else 0)


if __name__ == "__main__":
    main()
