"""Gutterfall candidate art sheets: peg sets, lit treatments, growth, catcher and launcher, backdrops,
fonts, HUD icons, and a 640x360 board glimpse.

Pack art is cropped at native size and only enlarged by a whole number with nearest-neighbour.
Kenney white art is the one thing tinted, always to a UI palette colour. Fills and pips are flat
palette colours. The one exception is lit treatment (c), an engine-tint preview, and it says so.

usage: python sheets.py [pegs lit growth catcher backdrops fonts hud glimpse]   (no args: all)
Writes PNGs to ../shots/.
"""
import random
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parent.parent / "shots"

# ---------------------------------------------------------------- pack paths
ART = Path("F:/UnityNVME/Art")
RAVEN = ART / "Sprites/Raven Megapack"
PREM = RAVEN / "Icons Premium/Full Spritesheet/16x16.png"
FREE = RAVEN / "Icons/Free - Raven Fantasy Icons/Separated Files/16x16"
TR = RAVEN / "Treasure, Currency, Gems and Loot/16x16.png"
GI = RAVEN / "General Itens and Tools/outline/16x16 outline.png"
GJ = RAVEN / "Gems and Jewels/With Outline/16x16.png"
MG = RAVEN / "Magic and Enchantment Items/16x16.png"
SS = RAVEN / "Skills and Spells/icons16x16.png"
AM = RAVEN / "Attributes, Menu and States/Outline/16x16.png"
MM = RAVEN / "Map Markers/16x16/16x16 Map Markers.png"
FA = RAVEN / "Farming, Food and Beverages/Outline/16x16.png"
AS = RAVEN / "Attributes, Skills, Spells and Scores/16x16.png"
AC = RAVEN / "Accessories/icons16x16.png"
GUI = RAVEN / "Menu, GUI, HUD and UI Kit - Starter Set/Content/Raven Fantasy GUI Starter Set.png"
ONEBIT = ART / "Sprites/UI/kenney_1-bit-pack/Tilesheet/monochrome-transparent_packed.png"
PROMPTS = ART / "Sprites/UI/kenney_input-prompts-pixel/Tiles"
K_RULE_PATH = ART / "Sprites/UI/kenney_fantasy-ui-borders/PNG/Default/Border/panel-border-015.png"
WINLU_SHIP = ART / "Sprites/Winlu/Winlu ship tilesheet/Winlu ship tilesheet/tilesets/Fantasy_Ship1_X.png"
WINLU_FARM = ART / "Sprites/Winlu/Winlu Farm/Farm tilesheet/tilesets/Fantasy_farm.png"
BGDIR = ART / "Backgrounds/2D Medieval Backgrounds Pack/320x180"
FONTS = ART / "Fonts"
PIXELOID = FONTS / "Pixeloid_Font_1_0/TrueType (.ttf)/PixeloidSans.ttf"
PIXELOID_B = FONTS / "Pixeloid_Font_1_0/TrueType (.ttf)/PixeloidSans-Bold.ttf"
ALAGARD = FONTS / "alagard/alagard.ttf"
KNIGHTWOOD = FONTS / "Knightwood 16px Pixel Font - v1.1 - tjtrewin.itch.io/Knightwood.ttf"
BASTARDA = FONTS / "PixelBastarda_2.01/2.00/PixelBastarda-Regular.ttf"
COMPASS = FONTS / "compass_9_v3/Compass 9.ttf"
MONOGRAM = Path("F:/UnityNVME/Fonts/monogram/ttf/monogram.ttf")

# Short source keys printed under each crop.
KEYS = {PREM: "P", TR: "TR", GI: "GI", GJ: "GJ", MG: "MG", SS: "SS", AM: "AM", MM: "MM", FA: "FA",
        AS: "AS", AC: "AC"}
LEGEND = ("P Icons Premium   fa Free icons file   TR Treasure   GI General Itens   GJ Gems   "
          "MG Magic   SS Skills and Spells   AM Attributes Menu   MM Map Markers   FA Farming   "
          "AS Attributes Skills   AC Accessories")


def T(n):
    """Rect of tile n on a 16-column sheet of 16 px tiles."""
    return ((n % 16) * 16, (n // 16) * 16, 16, 16)


def FAF(n):
    return FREE / f"fa{n}.png"


def K1(col, row):
    return (col * 16, row * 16, 16, 16)


def KP(n):
    return PROMPTS / f"tile_{n:04d}.png"


R16 = (0, 0, 16, 16)

# ---------------------------------------------------------------- every crop: id -> (label, path, rect)
CROPS = {
    # Set A: the orb family (free pack files) with Raven item icons for the types orbs cannot say
    "A.Plain": ("Plain", FAF(2121), R16),
    "A.Bell": ("Bell", GI, T(114)),
    "A.Glass": ("Glass", FAF(2124), R16),
    "A.Iron": ("Iron", FAF(2134), R16),
    "A.Brass": ("Brass", TR, T(2)),
    "A.Key": ("Key", FAF(2123), R16),
    "A.Spring": ("Spring", GI, T(148)),
    "A.Fuse": ("Fuse", PREM, T(7700)),
    "A.Prong": ("Prong", PREM, T(4485)),
    "A.Seed": ("Seed", FA, T(72)),
    "A.Hook": ("Hook", GI, T(128)),
    "A.Ball": ("Ball", GJ, T(165)),
    "A.Spent": ("Spent", FAF(2135), R16),
    "A.Stone": ("Stone", MG, T(26)),
    "A.Cracked": ("Cracked", MG, T(25)),
    "A.Bramble": ("Bramble", SS, T(394)),
    # Set B: Gems and Jewels shapes, one shape and one colour per type
    "B.Plain": ("Plain", GJ, T(42)),
    "B.Bell": ("Bell", GI, T(115)),
    "B.Glass": ("Glass", GJ, T(92)),
    "B.Iron": ("Iron", GJ, T(160)),
    "B.Brass": ("Brass", GJ, T(134)),
    "B.Key": ("Key", GJ, T(14)),
    "B.Spring": ("Spring", PREM, T(2090)),
    "B.Fuse": ("Fuse", PREM, T(3319)),
    "B.Prong": ("Prong", GJ, T(79)),
    "B.Seed": ("Seed", PREM, T(2080)),
    "B.Hook": ("Hook", PREM, T(6668)),
    "B.Ball": ("Ball", GJ, T(165)),
    "B.Spent": ("Spent", GJ, T(161)),
    "B.Stone": ("Stone", MG, T(26)),
    "B.Cracked": ("Cracked", MG, T(25)),
    "B.Bramble": ("Bramble", PREM, T(1258)),
    # Set C: Icons Premium round shields (wood, cross, spiky, medallion) and class pegs named by sprite
    "C.Plain": ("Plain", PREM, T(7664)),
    "C.Bell": ("Bell", PREM, T(290)),
    "C.Glass": ("Glass", PREM, T(7666)),
    "C.Iron": ("Iron", PREM, T(7686)),
    "C.Brass": ("Brass", PREM, T(7680)),
    "C.Key": ("Key", PREM, T(7703)),
    "C.Spring": ("Spring", PREM, T(325)),
    "C.Fuse": ("Fuse", PREM, T(7696)),
    "C.Prong": ("Prong", PREM, T(4466)),
    "C.Seed": ("Seed", PREM, T(1252)),
    "C.Hook": ("Hook", PREM, T(4499)),
    "C.Ball": ("Ball", GJ, T(165)),
    "C.Spent": ("Spent", PREM, T(7673)),
    "C.Stone": ("Stone", PREM, T(1706)),
    "C.Cracked": ("Cracked", PREM, T(1705)),
    "C.Bramble": ("Bramble", SS, T(393)),
    # class peg options, three per class
    "opt.horseshoe": ("Horseshoe", PREM, T(324)),
    "opt.toadstool": ("Toadstool", PREM, T(2090)),
    "opt.mushroom": ("Mushroom", PREM, T(2369)),
    "opt.firepot": ("Firepot", PREM, T(3319)),
    "opt.spiky": ("Burst shield", PREM, T(7700)),
    "opt.bomb": ("Bomb fallback", AS, T(290)),
    "opt.hatchet": ("Hatchet", PREM, T(4466)),
    "opt.shard": ("Shard", PREM, T(1262)),
    "opt.fork": ("Fork", PREM, T(4485)),
    "opt.bulb": ("Bulb", PREM, T(2080)),
    "opt.sprout": ("Sprout", PREM, T(1252)),
    "opt.seed": ("Seed", FA, T(72)),
    "opt.crook": ("Crook", PREM, T(4499)),
    "opt.hook": ("Hook", PREM, T(304)),
    "opt.ring": ("Ring", PREM, T(6668)),
    # growth series
    "g.copper": ("Copper", TR, T(0)),
    "g.silver": ("Silver", TR, T(1)),
    "g.gold": ("Gold", TR, T(2)),
    "g.ore": ("Ore", GJ, T(32)),
    "g.rough": ("Rough", GJ, T(34)),
    "g.cut": ("Cut", GJ, T(42)),
    "g.ring_cu": ("Copper", PREM, T(6668)),
    "g.ring_ag": ("Silver", PREM, T(6700)),
    "g.ring_au": ("Gold", PREM, T(6796)),
    # HUD
    "h.coin": ("Coin", TR, T(2)),
    "h.key": ("Key", TR, T(98)),
    "h.star": ("Star", AM, T(203)),
    "h.bolt": ("Lightning", AM, T(31)),
    "h.lock": ("Padlock", GI, T(105)),
    "h.bag": ("Coin bag", TR, T(29)),
    "h.hammer": ("Hammer", GI, T(157)),
    "h.anvil": ("Anvil", GI, T(156)),
    "h.pip_full": ("Ball", GUI, (2, 130, 12, 12)),
    "h.pip_empty": ("No ball", GUI, (66, 130, 12, 12)),
    "h.sparkle": ("Sparkle", PREM, T(3124)),
    "h.wind": ("Wind", AM, T(51)),
    "h.crater": ("Crater", MM, T(23)),
    "h.rocks": ("Rocks", PREM, T(2844)),
    "h.thorns": ("Thorns", SS, T(394)),
    "h.thorns2": ("Thorns", PREM, T(1258)),
    "h.rope": ("Rope", GI, T(130)),
    "h.rope2": ("Rope", PREM, T(6675)),
    "h.chain": ("Chain", TR, T(30)),
    "h.burst": ("Burst", SS, T(326)),
    # Kenney 1-Bit (white, tinted) and Input Prompts
    "k.ring": ("Ring", ONEBIT, K1(39, 13)),
    "k.sring": ("Small ring", ONEBIT, K1(27, 20)),
    "k.dots": ("Dotted ring", ONEBIT, K1(19, 14)),
    "k.brackets": ("Brackets", ONEBIT, K1(36, 12)),
    "k.d1": ("1", ONEBIT, K1(42, 14)),
    "k.d2": ("2", ONEBIT, K1(43, 14)),
    "k.d3": ("3", ONEBIT, K1(44, 14)),
    "k.d4": ("4", ONEBIT, K1(45, 14)),
    "k.d5": ("5", ONEBIT, K1(46, 14)),
    "k.d6": ("6", ONEBIT, K1(47, 14)),
    "k.mul": ("Multiply", ONEBIT, K1(38, 20)),
    "k.turn1": ("Turn", ONEBIT, K1(19, 20)),
    "k.turn2": ("Turn", ONEBIT, K1(20, 20)),
    "k.turn3": ("Turn", ONEBIT, K1(21, 20)),
    "k.turn4": ("Turn", ONEBIT, K1(22, 20)),
    "k.key": ("Key", ONEBIT, K1(32, 11)),
    "k.lock": ("Padlock", ONEBIT, K1(0, 10)),
    "k.coin": ("Coin", ONEBIT, K1(41, 3)),
    "p.esc": ("Esc", KP(17), R16),
    "p.lmb": ("Left click", KP(77), R16),
    "p.rmb": ("Right click", KP(78), R16),
    "p.q": ("Q", KP(85), R16),
    "p.e": ("E", KP(87), R16),
    "p.a": ("A", KP(120), R16),
    "p.d": ("D", KP(122), R16),
    # catcher and launcher
    "w.bucket": ("Bucket", WINLU_SHIP, (151, 6, 36, 40)),
    "w.cannon": ("Cannon", WINLU_SHIP, (482, 262, 44, 74)),
    "w.trough": ("Trough", WINLU_FARM, (100, 464, 92, 40)),
    "r.bucket": ("Bucket", GI, T(122)),
    "r.crossbow": ("Crossbow", PREM, T(1890)),
    # pegs_pick: bell options (Raven has no round bell; the Kenney 1-Bit bell is tinted)
    "bell.now": ("Current", GI, T(114)),
    "bell.k_gold": ("1-Bit bell (tint feae34)", ONEBIT, K1(47, 2)),
    "bell.k_pale": ("1-Bit bell (tint c7dcd0)", ONEBIT, K1(47, 2)),
    "bell.small": ("Small bell", PREM, T(2687)),
    "bell.disc": ("Gold disc", PREM, T(1862)),
    # Set D: Set A orbs, picked bell, class pegs named by city job
    "D.Plain": ("Plain", FAF(2121), R16),
    "D.Bell": ("Bell (1-Bit, feae34)", ONEBIT, K1(47, 2)),
    "D.Glass": ("Glass", FAF(2124), R16),
    "D.Iron": ("Iron", FAF(2134), R16),
    "D.Brass": ("Brass", TR, T(2)),
    "D.Key": ("Key", FAF(2123), R16),
    "D.Drum": ("Drum (horseshoe)", PREM, T(325)),
    "D.Squib": ("Squib (burst)", PREM, T(7700)),
    "D.Wedge": ("Wedge (hatchet)", PREM, T(4466)),
    "D.Seed": ("Seed (bulb)", PREM, T(2080)),
    "D.Hook": ("Hook (crook)", PREM, T(4499)),
    "D.Ball": ("Ball", GJ, T(165)),
    "D.Spent": ("Spent", FAF(2135), R16),
    "D.Stone": ("Stone", MG, T(26)),
    "D.Cracked": ("Cracked", MG, T(25)),
    "D.Bramble": ("Bramble", SS, T(394)),
    # pegs_pick: class pegs on the board colour
    "c1.shoe_fe": ("Horseshoe", PREM, T(323)),
    "c1.shoe_cu": ("Horseshoe", PREM, T(324)),
    "c1.shoe_au": ("Horseshoe", PREM, T(325)),
    "c1.hook_gi": ("Hook", GI, T(128)),
    "c1.hook_p": ("Hook", PREM, T(304)),
    "c1.crook": ("Crook", PREM, T(4499)),
    "c1.ring": ("Ring", PREM, T(6668)),
    "c1.seed": ("Seed", FA, T(72)),
    "c1.bulb": ("Bulb", PREM, T(2080)),
    "c1.sprout": ("Sprout", PREM, T(1252)),
    "c1.firepot": ("Firepot", PREM, T(3319)),
    "c1.burst": ("Burst", PREM, T(7700)),
    "c1.hatchet": ("Hatchet", PREM, T(4466)),
    "c1.shard": ("Shard", PREM, T(1262)),
}
TINTS = {"bell.k_gold": "#feae34", "bell.k_pale": "#c7dcd0", "D.Bell": "#feae34"}  # Kenney white art only

TYPES = ["Plain", "Bell", "Glass", "Iron", "Brass", "Key", "Spring", "Fuse", "Prong", "Seed", "Hook"]
EXTRAS = ["Ball", "Spent", "Stone", "Cracked", "Bramble"]
SET_NAMES = {"A": "Set A  orbs", "B": "Set B  gems", "C": "Set C  round shields"}
SET_CLASS = {"A": "Fuse", "B": "Spring", "C": "Hook"}  # the one class peg in each test field
OPTIONS = [("Spring", ["opt.horseshoe", "opt.toadstool", "opt.mushroom"]),
           ("Fuse", ["opt.firepot", "opt.spiky", "opt.bomb"]),
           ("Prong", ["opt.hatchet", "opt.shard", "opt.fork"]),
           ("Seed", ["opt.bulb", "opt.sprout", "opt.seed"]),
           ("Hook", ["opt.crook", "opt.hook", "opt.ring"])]
BACKDROPS = [("MBG1", [1, 2, 3, 4, 7], "board"), ("MBG2", [1, 2, 3, 4, 5, 6, 8], "board"),
             ("MBG5", [1, 2, 3, 4, 5, 6], "board"), ("MBG10", [1, 2, 3, 4, 5, 7], "board"),
             ("MBG12", [1, 2, 3, 4, 5, 6, 7], "stall"), ("MBG8", [1, 2, 3], "title")]


def hx(h):
    return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)


P = {"ink": hx("#181425"), "panel": hx("#262b44"), "raised": hx("#323353"), "hover": hx("#484a77"),
     "rule_dim": hx("#625565"), "rule": hx("#7f708a"), "rule_lit": hx("#9babb2"),
     "text": hx("#c7dcd0"), "bright": hx("#ffffff")}

# ---------------------------------------------------------------- loading
_sheets = {}
_crops = {}
EDGE = []


def load(path):
    if path not in _sheets:
        _sheets[path] = Image.open(path).convert("RGBA")
    return _sheets[path]


def get(cid):
    if cid not in _crops:
        _, path, (x, y, w, h) = CROPS[cid]
        c = load(path).crop((x, y, x + w, y + h))
        px = c.load()
        edge = [(i, 0) for i in range(w)] + [(i, h - 1) for i in range(w)]
        edge += [(0, j) for j in range(h)] + [(w - 1, j) for j in range(h)]
        hits = sum(1 for e in edge if px[e][3] > 0)
        if hits:
            EDGE.append((cid, hits))
        if cid in TINTS:
            c = tint(c, hx(TINTS[cid]))
        _crops[cid] = c
    return _crops[cid]


def source(cid):
    _, path, (x, y, w, h) = CROPS[cid]
    if path.parent == FREE:
        return path.stem
    if path.parent == PROMPTS:
        return "kp " + path.stem[-4:]
    if path == ONEBIT:
        return f"1bit {x // 16},{y // 16}"
    if path in (WINLU_SHIP, WINLU_FARM):
        return f"Winlu {x},{y}"
    if path == GUI:
        return f"GUI {x},{y}"
    return f"{KEYS[path]} {(y // 16) * 16 + x // 16}"


def big(img, s):
    return img.resize((img.width * s, img.height * s), Image.NEAREST)


def tint(white, colour):
    out = Image.new("RGBA", white.size, colour)
    out.putalpha(white.split()[3])
    return out


def brighter(img, k=1.4):
    r, g, b, a = img.split()
    f = lambda v: min(255, int(v * k))
    return Image.merge("RGBA", (r.point(f), g.point(f), b.point(f), a))


# ---------------------------------------------------------------- text and chrome
F9 = ImageFont.truetype(str(PIXELOID), 9)
F9B = ImageFont.truetype(str(PIXELOID_B), 9)


def text(img, xy, s, font=F9, fill=None):
    d = ImageDraw.Draw(img)
    d.fontmode = "1"
    d.text(xy, s, font=font, fill=fill or P["text"])


def text_w(s, font=F9):
    return int(font.getlength(s))


def heading(img, xy, s, scale=2):
    """Bold label drawn at native size, then enlarged by a whole number."""
    w = text_w(s, F9B) + 2
    t = Image.new("RGBA", (w, 12), (0, 0, 0, 0))
    text(t, (0, 0), s, F9B, P["bright"])
    img.alpha_composite(big(t, scale), xy)


K_RULE = Image.open(K_RULE_PATH).convert("RGBA")


def nine(src, w, h, m=4):
    """9-slice with tiled (never stretched) edges and centre, so a 2 px rule stays 2 px."""
    sw, sh = src.size
    xs = [(0, m, 0, m), (m, sw - m, m, w - m), (sw - m, sw, w - m, w)]  # src a..b -> dst c..d
    ys = [(0, m, 0, m), (m, sh - m, m, h - m), (sh - m, sh, h - m, h)]
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for sx0, sx1, dx0, dx1 in xs:
        for sy0, sy1, dy0, dy1 in ys:
            piece = src.crop((sx0, sy0, sx1, sy1))
            for dy in range(dy0, dy1, piece.height):
                for dx in range(dx0, dx1, piece.width):
                    part = piece.crop((0, 0, min(piece.width, dx1 - dx), min(piece.height, dy1 - dy)))
                    out.alpha_composite(part, (dx, dy))
    return out


def panel(w, h, fill, rule=None):
    out = Image.new("RGBA", (w, h), fill)
    if rule:
        out.alpha_composite(nine(tint(K_RULE, rule), w, h))
    return out


def rule_box(w, h, colour):
    return nine(tint(K_RULE, colour), w, h)


def flat(w, h, colour):
    return Image.new("RGBA", (w, h), colour)


def new_sheet(w, h):
    assert w < 1900 and h < 1900, (w, h)
    return Image.new("RGBA", (w, h), P["panel"])


def save(img, name):
    assert img.width < 1900 and img.height < 1900, (name, img.size)
    OUT.mkdir(parents=True, exist_ok=True)
    img.save(OUT / name)
    print("wrote", OUT / name, img.size)


# ---------------------------------------------------------------- cells
CELL_W = 16 * 6 + 6


def cell(sheet, x, y, cid, label=None, scale=6, ink=None, img=None, src=None):
    """Label and 1x sprite on one line, the enlarged sprite under it, the source under that."""
    art = img if img is not None else (get(cid) if cid else None)
    label = label if label is not None else (CROPS[cid][0] if cid else "open")
    font = F9B if cid or img is not None else F9
    text(sheet, (x, y + 4), label, font, ink or P["text"])
    lx = x + text_w(label, font) + 5
    if art is None:
        sheet.alpha_composite(rule_box(16, 16, P["rule_dim"]), (lx, y))
        sheet.alpha_composite(rule_box(16 * scale, 16 * scale, P["rule_dim"]), (x, y + 18))
        text(sheet, (x + 4, y + 18 + 16 * scale // 2 - 5), "open", F9, P["rule"])
        return
    sheet.alpha_composite(art, (lx, y + max(0, (16 - art.height) // 2)))
    sheet.alpha_composite(big(art, scale), (x, y + 18))
    text(sheet, (x, y + 20 + max(16, art.height) * scale), src if src is not None else source(cid), F9,
         P["rule_lit"])


CELL_H = 18 + 16 * 6 + 14

# ---------------------------------------------------------------- test field
GAP = 24
FIELD_COLS, FIELD_ROWS = 10, 4
FIELD_W, FIELD_H = 18 + 9 * GAP + 12 + 18, 18 + 3 * GAP + 18
FIELD_MIX = {(0, 2): "Key", (1, 7): "Key", (2, 1): "Key", (3, 5): "Key",
             (0, 6): "Bell", (2, 8): "Bell", (1, 3): "Glass", (3, 9): "Glass",
             (2, 4): "Iron", (0, 9): "Brass", (3, 1): "Brass", (1, 5): "CLASS"}
HITS = [(0, 4), (0, 5), (1, 4), (1, 5), (1, 6), (2, 5), (2, 6), (3, 6), (3, 7), (1, 7)]
MIX_LABEL = "28 Plain  4 Key  2 Bell  2 Glass  1 Iron  2 Brass  1 {}"


def centre(r, c):
    return 18 + c * GAP + (12 if r % 2 else 0), 18 + r * GAP


def paste_c(canvas, art, cx, cy):
    canvas.alpha_composite(art, (cx - art.width // 2, cy - art.height // 2))


def field(s, hits=(), mode=None, ring=None, mix=None):
    """40 pegs of set s on a ruled board, 1x. mode: None, 'spent', 'ring', 'tint'."""
    f = panel(FIELD_W, FIELD_H, P["panel"], P["rule"])
    for r in range(FIELD_ROWS):
        for c in range(FIELD_COLS):
            kind = (mix or FIELD_MIX).get((r, c), "Plain")
            kind = SET_CLASS[s] if kind == "CLASS" else kind
            art = get(kind if "." in kind else f"{s}.{kind}")
            hit = (r, c) in hits
            if hit and mode == "spent":
                art = get(f"{s}.Spent")
            elif hit and mode == "tint":
                art = brighter(art)
            cx, cy = centre(r, c)
            paste_c(f, art, cx, cy)
            if hit and mode == "ring":
                paste_c(f, ring, cx, cy)
    return f


# ---------------------------------------------------------------- 1. peg sets
def sheet_pegs():
    W = 16 * CELL_W + 20
    H = 30 + 3 * (16 + CELL_H + 8 + FIELD_H * 3 + 6) + 16 + CELL_H + 30
    sh = new_sheet(W, H)
    heading(sh, (10, 6), "Peg sets")
    y = 32
    for s in "ABC":
        heading(sh, (10, y), SET_NAMES[s], 1)
        y += 16
        for i, kind in enumerate(TYPES + EXTRAS):
            cid = f"{s}.{kind}"
            x = 10 + i * CELL_W
            if i == len(TYPES):
                ImageDraw.Draw(sh).line([(x - 4, y), (x - 4, y + CELL_H - 4)], fill=P["rule_dim"])
            cell(sh, x, y, cid if cid in CROPS else None, kind)
        y += CELL_H + 8
        f = field(s)
        sh.alpha_composite(f, (10, y))
        text(sh, (10, y + FIELD_H + 4), "1x", F9B)
        text(sh, (10, y + FIELD_H + 16), MIX_LABEL.format(SET_CLASS[s]), F9, P["rule_lit"])
        sh.alpha_composite(big(f, 3), (10 + FIELD_W + 16, y))
        text(sh, (10 + FIELD_W + 16 + FIELD_W * 3 + 6, y), "3x", F9B)
        y += FIELD_H * 3 + 6
    heading(sh, (10, y), "Class peg options", 1)
    y += 16
    x = 10
    for kind, opts in OPTIONS:
        text(sh, (x, y), kind, F9B, P["bright"])
        ImageDraw.Draw(sh).line([(x, y + 11), (x + 3 * CELL_W - 10, y + 11)], fill=P["rule"])
        for j, cid in enumerate(opts):
            cell(sh, x + j * CELL_W, y + 14, cid)
        x += 3 * CELL_W + 8
    y += 14 + CELL_H
    text(sh, (10, y + 2), LEGEND, F9, P["rule"])
    save(sh, "pegs_sets.png")


# ---------------------------------------------------------------- 2. lit treatments
def sheet_lit():
    ring_tests = [("k.ring", "bright", "centre", "Ring"), ("k.ring", "rule_lit", "centre", "Ring lit"),
                  ("k.sring", "bright", "centre", "Small"), ("k.sring", "bright", "corner", "Small"),
                  ("k.dots", "bright", "centre", "Dotted"), ("k.brackets", "bright", "centre", "Brackets")]
    W = 10 + FIELD_W + 16 + FIELD_W * 3 + 40
    H = 30 + 16 + CELL_H + 12 + 3 * (16 + FIELD_H * 3 + 12) + 10
    sh = new_sheet(W, H)
    heading(sh, (10, 6), "Lit treatments  Set A, 10 pegs hit")
    y = 32
    heading(sh, (10, y), "Kenney 1-Bit marks on Plain", 1)
    y += 16
    plain = get("A.Plain")
    for i, (cid, col, where, label) in enumerate(ring_tests):
        m = tint(get(cid), P[col])
        t = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        t.alpha_composite(plain)
        if where == "corner":
            t.alpha_composite(m, (5, -5))
        else:
            t.alpha_composite(m)
        cell(sh, 10 + i * (CELL_W + 10), y, None, label, img=t,
             src=f"{source(cid)} {'#ffffff' if col == 'bright' else '#9babb2'}")
    y += CELL_H + 12
    ring = tint(get("k.ring"), P["bright"])
    for tag, mode, label in [("a", "spent", "a  swap to Spent  fa2135"),
                             ("b", "ring", "b  Kenney ring 39,13 tinted #ffffff"),
                             ("c", "tint", "c  engine tint x1.4, preview only")]:
        heading(sh, (10, y), label, 1)
        y += 16
        f = field("A", HITS, mode, ring)
        sh.alpha_composite(f, (10, y))
        text(sh, (10, y + FIELD_H + 4), "1x", F9B)
        sh.alpha_composite(big(f, 3), (10 + FIELD_W + 16, y))
        text(sh, (10 + FIELD_W + 16 + FIELD_W * 3 + 6, y), "3x", F9B)
        y += FIELD_H * 3 + 12
    save(sh, "lit_treatments.png")


# ---------------------------------------------------------------- 3. growth
def pips_right(art, n):
    out = Image.new("RGBA", (20, 16), (0, 0, 0, 0))
    out.alpha_composite(art, (0, 0))
    d = ImageDraw.Draw(out)
    for i in range(n):
        d.rectangle([17, 12 - i * 4, 18, 13 - i * 4], fill=P["bright"])
    return out


def pips_below(art, n):
    out = Image.new("RGBA", (16, 20), (0, 0, 0, 0))
    out.alpha_composite(art, (0, 0))
    d = ImageDraw.Draw(out)
    x0 = 8 - (n * 4 - 2) // 2
    for i in range(n):
        d.rectangle([x0 + i * 4, 17, x0 + i * 4 + 1, 18], fill=P["bright"])
    return out


def sheet_growth():
    rows = [("Coins", ["A.Plain", "g.copper", "g.silver", "g.gold"], "L3 gold is the Brass sprite"),
            ("Gems", ["A.Plain", "g.ore", "g.rough", "g.cut"], ""),
            ("Rings", ["A.Plain", "g.ring_cu", "g.ring_ag", "g.ring_au"], ""),
            ("Pips right", None, "flat 2x2 pips, #ffffff"),
            ("Pips below", None, "flat 2x2 pips, #ffffff")]
    step = 20 * 6 + 12
    W = 10 + 4 * step + 8 + 4 * 24 * 3 + 30
    H = 32 + len(rows) * (16 + CELL_H + 4 * 6 + 12) + 10
    sh = new_sheet(W, H)
    heading(sh, (10, 6), "Plain peg growth  L0 to L3")
    y = 32
    plain = get("A.Plain")
    for name, ids, note in rows:
        heading(sh, (10, y), name, 1)
        if note:
            text(sh, (10 + text_w(name, F9B) + 12, y + 2), note, F9, P["rule_lit"])
        y += 16
        arts = []
        for lvl in range(4):
            x = 10 + lvl * step
            if ids:
                arts.append(get(ids[lvl]))
                cell(sh, x, y, ids[lvl], f"L{lvl} {CROPS[ids[lvl]][0]}" if lvl else "L0 Plain")
            else:
                a = pips_right(plain, lvl) if name == "Pips right" else pips_below(plain, lvl)
                arts.append(a)
                cell(sh, x, y, None, f"L{lvl}", img=a, src="fa2121 + pips" if lvl else "fa2121")
        # the four levels side by side on a small ruled strip, 1x and 3x
        strip = panel(4 * 24 + 8, 28, P["panel"], P["rule"])
        for lvl, a in enumerate(arts):
            strip.alpha_composite(a, (8 + lvl * 24 - (1 if a.width == 20 else 0), 6))
        sx = 10 + 4 * step + 8
        sh.alpha_composite(strip, (sx, y + 18))
        sh.alpha_composite(big(strip, 3), (sx, y + 18 + 34))
        y += CELL_H + 4 * 6 + 12
    save(sh, "growth.png")


# ---------------------------------------------------------------- 4. catcher and launcher
SCN_W, SCN_H = 180, 200


def kenney_cup(w=40, h=16):
    cup = panel(w, h, P["raised"], P["rule_lit"])
    ImageDraw.Draw(cup).rectangle([4, 0, w - 5, 1], fill=(0, 0, 0, 0))
    return cup


def kenney_chute(w=20, h=20):
    ch = panel(w, h, P["ink"], P["rule_lit"])
    ImageDraw.Draw(ch).rectangle([5, h - 2, w - 6, h - 1], fill=(0, 0, 0, 0))
    return ch


def scene(option):
    sc = panel(SCN_W, SCN_H, P["panel"], P["rule"])
    ball = get("A.Ball")
    pegs = [(r, c) for r in range(3) for c in range(6)]
    for r, c in pegs:
        kind = "Key" if (r, c) in ((0, 1), (2, 4)) else "Plain"
        cx = 30 + c * GAP + (12 if r % 2 else 0)
        paste_c(sc, get(f"A.{kind}"), cx, 92 + r * GAP)
    if option == 1:
        ch = kenney_chute()
        sc.alpha_composite(ch, (SCN_W // 2 - 10, 6))
        paste_c(sc, ball, SCN_W // 2, 16)
        cup = kenney_cup()
        sc.alpha_composite(cup, (96, SCN_H - 6 - cup.height))
    elif option == 2:
        can = get("w.cannon")
        sc.alpha_composite(can, (SCN_W // 2 - can.width // 2, 2))
        bk = get("w.bucket")
        sc.alpha_composite(bk, (100, SCN_H - 4 - bk.height))
    else:
        ch = kenney_chute(44, 20)
        sc.alpha_composite(ch, (SCN_W // 2 - 22, 6))
        for i in range(3):
            paste_c(sc, ball, SCN_W // 2 - 12 + i * 12, 16)
        tr = get("w.trough")
        sc.alpha_composite(tr, (70, SCN_H - 4 - tr.height))
    paste_c(sc, ball, 70, 66)
    return sc


def sheet_catcher():
    opts = [(1, "1  Kenney rule cup and chute", "rule 015 on raised and ink fills"),
            (2, "2  Winlu bucket and cannon", "Winlu ship 151,6  482,262"),
            (3, "3  Winlu trough, chute with queue", "Winlu farm 100,464")]
    W = 3 * (SCN_W * 3 + 16) + 10
    H = 32 + 16 + SCN_H * 3 + 12 + SCN_H + 30 + CELL_H + 20
    sh = new_sheet(W, H)
    heading(sh, (10, 6), "Catcher and launcher")
    y = 32
    for i, (o, title, note) in enumerate(opts):
        x = 10 + i * (SCN_W * 3 + 16)
        heading(sh, (x, y), title, 1)
        sc = scene(o)
        sh.alpha_composite(big(sc, 3), (x, y + 16))
        sh.alpha_composite(sc, (x, y + 16 + SCN_H * 3 + 12))
        text(sh, (x + SCN_W + 10, y + 16 + SCN_H * 3 + 12), "1x", F9B)
        text(sh, (x + SCN_W + 10, y + 16 + SCN_H * 3 + 26), note, F9, P["rule_lit"])
    y += 16 + SCN_H * 3 + 12 + SCN_H + 14
    heading(sh, (10, y), "Parts", 1)
    y += 16
    parts = [(None, "Cup", kenney_cup(), "Kenney 015"), (None, "Chute", kenney_chute(), "Kenney 015"),
             ("r.bucket", None, None, None), ("r.crossbow", None, None, None)]
    x = 10
    for cid, label, img, src in parts:
        if img is not None:
            text(sh, (x, y + 4), label, F9B)
            sh.alpha_composite(img, (x + text_w(label, F9B) + 5, y))
            sh.alpha_composite(big(img, 3), (x, y + 22))
            text(sh, (x, y + 24 + img.height * 3), src, F9, P["rule_lit"])
            x += max(img.width * 3, 60) + 16
        else:
            cell(sh, x, y, cid)
            x += CELL_W + 10
    text(sh, (x + 10, y + 4), "Raven 16 px parts, for scale", F9, P["rule_lit"])
    save(sh, "catcher_launcher.png")


# ---------------------------------------------------------------- 5. backdrops
def backdrop(name, layers):
    canvas = Image.new("RGBA", (320, 180), P["ink"])
    for n in layers:
        canvas.alpha_composite(load(BGDIR / f"{name} layer{n}.png"))
    return canvas


def sheet_backdrops():
    W = 2 * (640 + 12) + 10
    H = 32 + 2 * (180 + 18) + 3 * (360 + 22) + 10
    sh = new_sheet(W, H)
    heading(sh, (10, 6), "Backdrops  320x180")
    y = 32
    comps = [(n, l, use, backdrop(n, l)) for n, l, use in BACKDROPS]
    for i, (n, l, use, im) in enumerate(comps):
        x = 10 + (i % 3) * (320 + 12)
        yy = y + (i // 3) * (180 + 18)
        sh.alpha_composite(im, (x, yy))
        text(sh, (x, yy + 182), f"{n} {use}  layers {','.join(map(str, l))}  1x", F9B)
    y += 2 * (180 + 18)
    for i, (n, l, use, im) in enumerate(comps):
        x = 10 + (i % 2) * (640 + 12)
        yy = y + (i // 2) * (360 + 22)
        sh.alpha_composite(big(im, 2), (x, yy))
        text(sh, (x, yy + 363), f"{n} {use}  2x", F9B)
    save(sh, "backdrops.png")


# ---------------------------------------------------------------- 6. fonts
def sheet_fonts():
    fonts = [("Pixeloid Sans 9", PIXELOID, 9), ("Pixeloid Sans Bold 9", PIXELOID_B, 9),
             ("alagard 16", ALAGARD, 16), ("Knightwood 16", KNIGHTWOOD, 16),
             ("PixelBastarda 16", BASTARDA, 16), ("Compass 9 at 16", COMPASS, 16),
             ("monogram 16", MONOGRAM, 16)]
    lines = ["Base 240 x Mult 6 = 1,440", "Balls 7/10   Coin 12", "Gutterfall"]
    W = 900
    H = 32 + sum(max((s + 6) * 9, 14 + (s + 6) * 3 + 14) + 8 for _, _, s in fonts)
    sh = new_sheet(W, H)
    heading(sh, (10, 6), "Fonts")
    y = 32
    for name, path, size in fonts:
        f = ImageFont.truetype(str(path), size)
        lh = size + 6
        block = Image.new("RGBA", (420, lh * 3), (0, 0, 0, 0))
        for i, s in enumerate(lines):
            text(block, (0, i * lh), s, f, P["bright"])
        text(sh, (10, y), name, F9B, P["rule_lit"])
        sh.alpha_composite(block, (10, y + 14))
        text(sh, (10, y + 14 + lh * 3 + 2), "1x", F9, P["rule"])
        sh.alpha_composite(big(block.crop(block.getbbox() and (0, 0, 290, lh * 3)), 3), (300, y))
        y += max(lh * 9, 14 + lh * 3 + 14) + 8
    save(sh, "fonts.png")


# ---------------------------------------------------------------- 7. HUD icons
def sheet_hud():
    rows = [("Raven HUD",
             ["h.coin", "h.key", "h.star", "h.bolt", "h.lock", "h.bag", "h.hammer", "h.anvil",
              "h.pip_full", "h.pip_empty", "h.sparkle", "h.burst", "open:Dice", "open:Tongs",
              "open:Multiply"], None),
            ("Charms  AC 320-331", None, None),
            ("Marks",["h.wind", "h.crater", "h.rocks", "h.thorns", "h.thorns2", "h.rope", "h.rope2",
                       "h.chain"], None),
            ("Kenney 1-Bit, tinted #c7dcd0", ["k.d1", "k.d2", "k.d3", "k.d4", "k.d5", "k.d6", "k.mul",
                                              "k.turn1", "k.turn2", "k.turn3", "k.turn4", "k.key",
                                              "k.lock", "k.coin"], "tint"),
            ("Prompts", ["p.esc", "p.lmb", "p.rmb", "p.q", "p.e", "p.a", "p.d"], None)]
    for i in range(12):
        CROPS[f"ac.{i}"] = (f"Charm {i + 1}", AC, T(320 + i))
    rows[1] = ("Charms  AC 320-331", [f"ac.{i}" for i in range(12)], None)
    W = 16 * CELL_W + 20
    H = 32 + len(rows) * (16 + CELL_H + 8) + 10
    sh = new_sheet(W, H)
    heading(sh, (10, 6), "HUD icons")
    y = 32
    for title, ids, mode in rows:
        heading(sh, (10, y), title, 1)
        y += 16
        for i, cid in enumerate(ids):
            x = 10 + i * CELL_W
            if cid.startswith("open:"):
                cell(sh, x, y, None, cid[5:])
            elif mode == "tint":
                cell(sh, x, y, cid, img=tint(get(cid), P["text"]))
            elif cid.startswith("h.pip"):
                a = get(cid)
                t = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
                t.alpha_composite(a, (2, 2))
                cell(sh, x, y, cid, img=t)
            else:
                cell(sh, x, y, cid)
        y += CELL_H + 8
    save(sh, "hud_icons.png")


# ---------------------------------------------------------------- 8. board glimpse
def sheet_glimpse():
    g = big(backdrop("MBG1", [1, 2, 3, 4, 7]), 2)
    bx, by, bw, bh = 140, 10, 360, 340
    g.alpha_composite(panel(bw, bh, P["panel"], P["rule"]), (bx, by))
    # staggered grid, two open lanes, thinned at random (fixed seed) to 75 pegs
    rng = random.Random(7)
    spots = []
    for r in range(10):
        for c in range(14):
            if c in (4, 9):
                continue
            spots.append((r, c, bx + 20 + c * GAP + (12 if r % 2 else 0), by + 70 + r * GAP))
    spots = sorted(rng.sample(spots, 75))
    order = ["Key"] * 8 + ["Bell"] * 4 + ["Glass"] * 3 + ["Iron"] * 2 + ["Brass"] * 3 + ["Fuse"] * 3
    special = dict(zip(rng.sample(range(len(spots)), len(order)), order))
    for i, (r, c, x, y) in enumerate(spots):
        paste_c(g, get(f"A.{special.get(i, 'Plain')}"), x, y)
    count = len(spots)
    ch = kenney_chute()
    g.alpha_composite(ch, (bx + bw // 2 - 10, by + 8))
    paste_c(g, get("A.Ball"), bx + bw // 2, by + 18)
    cup = kenney_cup()
    g.alpha_composite(cup, (bx + 210, by + bh - 6 - cup.height))
    paste_c(g, get("A.Ball"), bx + 150, by + 52)
    # side panels
    lp = panel(124, 120, P["panel"], P["rule"])
    text(lp, (10, 10), "Balls", F9B, P["text"])
    for i in range(10):
        lp.alpha_composite(get("h.pip_full" if i < 7 else "h.pip_empty"), (10 + (i % 5) * 14, 24 + (i // 5) * 14))
    text(lp, (10, 62), "Coin", F9B, P["text"])
    lp.alpha_composite(get("h.coin"), (10, 74))
    text(lp, (30, 78), "12", F9B, P["bright"])
    g.alpha_composite(lp, (8, 10))
    rp = panel(124, 120, P["panel"], P["rule"])
    text(rp, (10, 10), "Base", F9B, P["text"])
    text(rp, (60, 10), "240", F9B, P["bright"])
    text(rp, (10, 24), "x Mult", F9B, P["text"])
    text(rp, (60, 24), "6", F9B, P["bright"])
    text(rp, (10, 50), "Meter", F9B, P["text"])
    d = ImageDraw.Draw(rp)
    d.rectangle([10, 64, 113, 71], fill=P["ink"])
    d.rectangle([11, 65, 11 + 60, 70], fill=P["rule_lit"])
    g.alpha_composite(rp, (508, 10))
    text(g, (8, 346), "glimpse, not the mock", F9, P["bright"])
    save(g, "glimpse_board.png")
    save(big(g, 2), "glimpse_board_2x.png")
    print("glimpse pegs:", count)


# ---------------------------------------------------------------- 9. peg picks
BELL_OPTIONS = ["bell.now", "bell.k_gold", "bell.k_pale", "bell.small", "bell.disc"]
D_TYPES = ["Plain", "Bell", "Glass", "Iron", "Brass", "Key", "Drum", "Squib", "Wedge", "Seed", "Hook"]
FIELD_MIX_D = dict(FIELD_MIX)
FIELD_MIX_D.update({(1, 5): "Drum", (0, 4): "Squib", (1, 1): "Wedge", (2, 6): "Seed", (3, 7): "Hook"})
ON_BOARD = ["c1.shoe_fe", "c1.shoe_cu", "c1.shoe_au", "c1.hook_gi", "c1.hook_p", "c1.crook", "c1.ring",
            "c1.seed", "c1.bulb", "c1.sprout", "c1.firepot", "c1.burst", "c1.hatchet", "c1.shard"]
PICK_W = 16 * 6 + 12


PICK_TOP = 26  # two label lines above the 6x sprite


def pick_cell(sh, x, y, cid):
    """Name, then '(what it is)' under it, the 6x sprite, then the source id with the 1x sprite after it."""
    art = get(cid)
    name, _, sub = CROPS[cid][0].partition(" (")
    text(sh, (x, y), name, F9B)
    if sub:
        text(sh, (x, y + 11), "(" + sub, F9, P["rule_lit"])
    sh.alpha_composite(big(art, 6), (x, y + PICK_TOP))
    src = source(cid)
    sy = y + PICK_TOP + 96 + 6
    text(sh, (x, sy), src, F9, P["rule_lit"])
    sh.alpha_composite(art, (x + text_w(src) + 6, sy - 4))


def sheet_pick():
    W = 16 * PICK_W + 20
    row_h = PICK_TOP + 96 + 22
    H = (32 + (16 + row_h + 8) + (16 + FIELD_H + 18 + 8) + (16 + row_h + 8 + FIELD_H * 3 + 30)
         + (16 + 16 + 48 + 6 + 96 + 18) + 20)
    sh = new_sheet(W, H)
    used = set(BELL_OPTIONS) | {f"D.{k}" for k in D_TYPES + EXTRAS} | set(ON_BOARD)
    heading(sh, (10, 6), "Peg picks")
    y = 32
    heading(sh, (10, y), "Bell options", 1)
    text(sh, (10 + text_w("Bell options", F9B) + 12, y + 2), "Raven has no round bell", F9, P["rule_lit"])
    y += 16
    for i, cid in enumerate(BELL_OPTIONS):
        pick_cell(sh, 10 + i * PICK_W, y, cid)
    y += row_h + 8
    heading(sh, (10, y), "Bell options on the Set D board  1x", 1)
    y += 16
    for i, cid in enumerate(BELL_OPTIONS):
        x = 10 + i * (FIELD_W + 16)
        mix = {k: (cid if v == "Bell" else v) for k, v in FIELD_MIX_D.items()}
        sh.alpha_composite(field("D", mix=mix), (x, y))
        name = CROPS[cid][0].partition(" (")[0]
        tag = f"  tint {TINTS[cid][1:]}" if cid in TINTS else ""
        text(sh, (x, y + FIELD_H + 4), f"{name}  {source(cid)}{tag}", F9, P["rule_lit"])
    y += FIELD_H + 18 + 8
    heading(sh, (10, y), "Set D  mix", 1)
    y += 16
    for i, kind in enumerate(D_TYPES + EXTRAS):
        x = 10 + i * PICK_W
        if i == len(D_TYPES):
            ImageDraw.Draw(sh).line([(x - 4, y), (x - 4, y + row_h - 4)], fill=P["rule_dim"])
        pick_cell(sh, x, y, f"D.{kind}")
    y += row_h + 8
    f = field("D", mix=FIELD_MIX_D)
    sh.alpha_composite(f, (10, y))
    text(sh, (10, y + FIELD_H + 4), "1x", F9B)
    text(sh, (10, y + FIELD_H + 16), "24 Plain  4 Key  2 Bell  2 Glass  1 Iron  2 Brass", F9, P["rule_lit"])
    text(sh, (10, y + FIELD_H + 28), "1 each Drum Squib Wedge Seed Hook", F9, P["rule_lit"])
    sh.alpha_composite(big(f, 3), (10 + FIELD_W + 16, y))
    text(sh, (10 + FIELD_W + 16 + FIELD_W * 3 + 6, y), "3x", F9B)
    y += FIELD_H * 3 + 30
    heading(sh, (10, y), "Class pegs at 1x on the board colour", 1)
    y += 16
    for i, cid in enumerate(ON_BOARD):
        x = 10 + i * (PICK_W + 6)
        art = get(cid)
        text(sh, (x, y), CROPS[cid][0], F9B)
        text(sh, (x + 70, y), "1x", F9, P["rule"])
        sh.alpha_composite(art, (x + 84, y - 2))
        sh.alpha_composite(big(art, 3), (x, y + 16))
        text(sh, (x + 54, y + 16), "3x", F9, P["rule"])
        sh.alpha_composite(big(art, 6), (x, y + 16 + 48 + 6))
        text(sh, (x, y + 16 + 48 + 6 + 96 + 4), source(cid), F9, P["rule_lit"])
    y += 16 + 48 + 6 + 96 + 18
    text(sh, (10, y), LEGEND, F9, P["rule"])
    save(sh, "pegs_pick.png")
    touching = [(c, n) for c, n in EDGE if c in used]
    print("pick crops touching their tile edge:", ", ".join(f"{c} {source(c)} ({n})" for c, n in touching))


SHEETS = {"pegs": sheet_pegs, "lit": sheet_lit, "growth": sheet_growth, "catcher": sheet_catcher,
          "backdrops": sheet_backdrops, "fonts": sheet_fonts, "hud": sheet_hud, "glimpse": sheet_glimpse,
          "pick": sheet_pick}

if __name__ == "__main__":
    for name in sys.argv[1:] or SHEETS:
        SHEETS[name]()
    if EDGE:
        print("crops with opaque pixels on their edge:", ", ".join(f"{c} ({n})" for c, n in EDGE))
