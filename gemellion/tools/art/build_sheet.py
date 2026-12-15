"""Gem duel art-direction sheet and mock duel screen, round 2: Kenney rules on flat fills.

Gems, icons and portraits are pack crops. UI chrome is Kenney Fantasy UI Borders (CC0 white line
art, tinted) over flat fills. Every fill, tint and text colour comes from UI_PALETTE, and every
UI_PALETTE colour appears in the Raven sheets.
Laid out at native pixel size, then enlarged with nearest-neighbour.
Writes: art_sheet.png (3x), mock_duel_3x.png (1920x1080), mock_duel_2x.png (review copy).
"""
import random
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps

OUT = Path(sys.argv[1])
ART = Path("F:/UnityNVME/Art")
RAVEN = ART / "Sprites/Raven Megapack"
GUI = RAVEN / "Menu, GUI, HUD and UI Kit - Starter Set/Content/Raven Fantasy GUI Starter Set.png"
GEMS = RAVEN / "Gems and Jewels/With Outline/16x16.png"
SPELLS = RAVEN / "Attributes, Skills, Spells and Scores/16x16.png"
STATES = RAVEN / "Attributes, Menu and States/Outline/16x16.png"
CRAFT = RAVEN / "Crafting Materials/16x16.png"
MAGIC = RAVEN / "Magic and Enchantment Items/16x16.png"
KENNEY = ART / "Sprites/UI/kenney_fantasy-ui-borders/PNG/Default"
PORT = ART / "Sprites/Portraits"
BGDIR = ART / "Backgrounds/2D Medieval Backgrounds Pack/320x180"
FONTS = ART / "Fonts"


def hx(h):
    return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)


UI_PALETTE = {
    "ink": hx("#181425"),       # deepest navy, Raven outline colour
    "panel": hx("#262b44"),
    "raised": hx("#323353"),
    "hover": hx("#484a77"),
    "mark": hx("#3e3546"),
    "rule_dim": hx("#625565"),
    "rule": hx("#7f708a"),
    "rule_lit": hx("#9babb2"),
    "text": hx("#c7dcd0"),
    "bright": hx("#ffffff"),
}
P = UI_PALETTE
AUDIT = []


def load(p):
    return Image.open(p).convert("RGBA")


def crop(img, x, y, w, h, name):
    c = img.crop((x, y, x + w, y + h))
    px = c.load()
    edge = [(i, 0) for i in range(w)] + [(i, h - 1) for i in range(w)]
    edge += [(0, j) for j in range(h)] + [(w - 1, j) for j in range(h)]
    AUDIT.append((name, w, h, sum(1 for e in edge if px[e][3] > 0)))
    return c


def tile16(sheet, idx, name):
    return crop(sheet, (idx % 16) * 16, (idx // 16) * 16, 16, 16, name)


def tint(white_art, colour):
    """Kenney line art is white; multiply it to a palette colour, keeping alpha."""
    r, g, b, a = white_art.split()
    solid = Image.new("RGBA", white_art.size, colour)
    solid.putalpha(a)
    return solid


def tile_fill(piece, w, h):
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y in range(0, h, piece.height):
        for x in range(0, w, piece.width):
            out.alpha_composite(piece, (x, y))
    return out


def nine(src, w, h, m):
    sw, sh = src.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.alpha_composite(tile_fill(src.crop((m, m, sw - m, sh - m)), w - 2 * m, h - 2 * m), (m, m))
    out.alpha_composite(tile_fill(src.crop((m, 0, sw - m, m)), w - 2 * m, m), (m, 0))
    out.alpha_composite(tile_fill(src.crop((m, sh - m, sw - m, sh)), w - 2 * m, m), (m, h - m))
    out.alpha_composite(tile_fill(src.crop((0, m, m, sh - m)), m, h - 2 * m), (0, m))
    out.alpha_composite(tile_fill(src.crop((sw - m, m, sw, sh - m)), m, h - 2 * m), (w - m, m))
    for (sx, sy), (dx, dy) in [((0, 0), (0, 0)), ((sw - m, 0), (w - m, 0)),
                               ((0, sh - m), (0, h - m)), ((sw - m, sh - m), (w - m, h - m))]:
        out.alpha_composite(src.crop((sx, sy, sx + m, sy + m)), (dx, dy))
    return out


def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def tones(art):
    """Light, mid and dark fill colours taken from an icon's own commonest colours."""
    counts = {}
    for c in art.get_flattened_data():
        if c[3] == 255:
            counts[c[:3]] = counts.get(c[:3], 0) + 1
    ranked = [c for c in sorted(counts, key=lambda c: -counts[c]) if 40 < lum(c) < 240][:3]
    ranked.sort(key=lum, reverse=True)
    while len(ranked) < 3:
        ranked.append(ranked[-1])
    return [c + (255,) for c in ranked]


# ---------------------------------------------------------------- sources
gui = load(GUI)
gems_sheet = load(GEMS)
spells = load(SPELLS)
states = load(STATES)
craft = load(CRAFT)
magic = load(MAGIC)

K_RULE = load(KENNEY / "Border/panel-border-015.png")
K_CORNER = load(KENNEY / "Border/panel-border-000.png")
K_DIVIDER = load(KENNEY / "Divider Fade/divider-fade-002.png")

HEART = crop(gui, 0, 96, 16, 16, "heart")
HOURGLASS = crop(gui, 163, 50, 11, 11, "hourglass")
PADLOCK_S = crop(gui, 132, 82, 9, 11, "small padlock")

ROW = {"R": 0, "B": 4, "G": 6, "Y": 8}
SET_B = {"R": 6, "B": 9, "G": 10, "Y": 4}


def gem(colour, shape):
    return crop(gems_sheet, shape * 16, ROW[colour] * 16, 16, 16, f"gem {colour}{shape}")


SKULL = crop(gems_sheet, 8 * 16, 10 * 16, 16, 16, "skull white")
GEM = {k: gem(k, v) for k, v in SET_B.items()}
GEM["S"] = SKULL
FILL = {k: tones(GEM[k]) for k in "RBGY"}
HP_FILL = tones(HEART)

ICON = {
    "Wall": tile16(craft, 37, "icon wall"),
    "Rubble": tile16(spells, 157, "icon rubble"),
    "Bulwark": tile16(spells, 7, "icon bulwark"),
    "Quarry": tile16(spells, 608, "icon quarry"),
    "Edge": tile16(spells, 73, "icon edge"),
    "Lunge": tile16(spells, 14, "icon lunge"),
    "Riposte": tile16(spells, 64, "icon riposte"),
    "Feint": tile16(spells, 67, "icon feint"),
    "Plant": tile16(spells, 290, "icon plant"),
    "Guard": tile16(spells, 7, "icon guard"),
    "Ward": tile16(states, 113, "icon ward"),
    "Daze": tile16(states, 30, "icon daze"),
    "Extra turn": tile16(spells, 528, "icon extra turn"),
    "Strike": tile16(states, 16, "icon strike"),
}
STONE = tile16(craft, 34, "stone cluster light")
BOMB = tile16(spells, 290, "bomb")
CLOUD = tile16(states, 49, "cloud")
RUNE = tile16(magic, 30, "rune stone")

f_title = ImageFont.truetype(str(FONTS / "alagard/alagard.ttf"), 16)
f_title_b = ImageFont.truetype(str(FONTS / "PixelBastarda_2.01/2.00/PixelBastarda-Regular.ttf"), 16)
f_body = ImageFont.truetype(str(FONTS / "Pixeloid_Font_1_0/TrueType (.ttf)/PixeloidSans.ttf"), 9)
f_bold = ImageFont.truetype(str(FONTS / "Pixeloid_Font_1_0/TrueType (.ttf)/PixeloidSans-Bold.ttf"), 9)


def text(img, xy, s, font, colour):
    d = ImageDraw.Draw(img)
    d.fontmode = "1"
    d.text(xy, s, font=font, fill=colour)


def text_w(s, font):
    return int(font.getlength(s))


# ---------------------------------------------------------------- chrome
def panel(w, h, fill, rule, inset=0, shadow=False):
    out = Image.new("RGBA", (w + (2 if shadow else 0), h + (2 if shadow else 0)), (0, 0, 0, 0))
    d = ImageDraw.Draw(out)
    if shadow:
        d.rectangle([2, 2, w + 1, h + 1], fill=P["ink"])
    d.rectangle([0, 0, w - 1, h - 1], fill=fill)
    if rule:
        out.alpha_composite(nine(tint(K_RULE, rule), w - 2 * inset, h - 2 * inset, 4), (inset, inset))
    return out


def cursor(size=24):
    return nine(tint(K_RULE, P["bright"]), size, size, 4)


def divider(width, colour, flip=False):
    d = tint(K_DIVIDER, colour)
    if width < d.width:
        d = d.crop((d.width - width, 0, d.width, d.height))
    return ImageOps.mirror(d) if flip else d


def bar(length, frac, fill_tones):
    b = Image.new("RGBA", (length, 6), (0, 0, 0, 0))
    d = ImageDraw.Draw(b)
    d.rectangle([0, 0, length - 1, 5], fill=P["ink"])
    d.rectangle([1, 1, length - 2, 4], fill=P["panel"])
    n = int((length - 2) * frac)
    if n > 0:
        light, mid, dark = fill_tones
        for row, colour in zip(range(1, 5), [light, mid, mid, dark]):
            d.line([(1, row), (n, row)], fill=colour)
    return b


def skill_button(name, icon, costs, state, w=100, h=40):
    fill, rule, ink = {"ready": (P["raised"], P["rule"], P["text"]),
                       "hover": (P["hover"], P["text"], P["bright"]),
                       "locked": (P["panel"], P["raised"], P["rule"])}[state]
    b = panel(w, h, fill, rule)
    b.alpha_composite(icon, (6, 5))
    text(b, (26, 7), name, f_bold, ink)
    x = 6
    for colour, n in costs:
        b.alpha_composite(GEM[colour], (x, 20))
        text(b, (x + 17, 24), str(n), f_bold, ink)
        x += 17 + text_w(str(n), f_bold) + 6
    return b


def portrait_frame(p):
    f = panel(p.width + 8, p.height + 8, P["ink"], P["rule"])
    f.alpha_composite(p, (4, 4))
    return f


def cell_bg(r, c):
    return P["panel"] if (r + c) % 2 == 0 else P["raised"]


def marked_cell():
    return panel(24, 24, P["mark"], P["rule"])


def make_board(seed, stones=()):
    rng = random.Random(seed)
    kinds = ["R", "B", "G", "Y", "S"]
    weights = [5, 5, 5, 5, 3]
    g = [[None] * 8 for _ in range(8)]
    for r in range(8):
        for c in range(8):
            while True:
                k = rng.choices(kinds, weights)[0]
                if c >= 2 and g[r][c - 1] == k and g[r][c - 2] == k:
                    continue
                if r >= 2 and g[r - 1][c] == k and g[r - 2][c] == k:
                    continue
                break
            g[r][c] = k
    for r, c in stones:
        g[r][c] = "stone"
    nxt = [rng.choices(kinds, weights)[0] for _ in range(8)]
    return g, nxt


def draw_board(canvas, x, y, grid, nxt, cursor_at=None):
    strip = panel(200, 24, P["ink"], P["raised"])
    for c, k in enumerate(nxt):
        strip.alpha_composite(GEM[k], (8 + c * 24, 4))
    canvas.alpha_composite(strip, (x, y))
    frame = panel(200, 200, P["ink"], P["hover"], shadow=True)
    d = ImageDraw.Draw(frame)
    for r in range(8):
        for c in range(8):
            cx, cy = 4 + c * 24, 4 + r * 24
            k = grid[r][c]
            if k == "stone":
                frame.alpha_composite(marked_cell(), (cx, cy))
                frame.alpha_composite(STONE, (cx + 4, cy + 4))
            else:
                d.rectangle([cx, cy, cx + 23, cy + 23], fill=cell_bg(r, c))
                frame.alpha_composite(GEM[k], (cx + 4, cy + 4))
    if cursor_at:
        r, c = cursor_at
        frame.alpha_composite(cursor(), (4 + c * 24, 4 + r * 24))
    canvas.alpha_composite(frame, (x, y + 26))


def player_panel(canvas, x, name, port, hp, hpmax, mana, mirror=False):
    pnl = panel(204, 108, P["panel"], P["hover"], shadow=True)
    pf = portrait_frame(port)
    pnl.alpha_composite(pf, (204 - 6 - pf.width if mirror else 6, 6))
    tx = 8 if mirror else 84
    text(pnl, (tx, 6), name, f_title, P["bright"])
    pnl.alpha_composite(HEART, (tx, 26))
    pnl.alpha_composite(bar(60, hp / hpmax, HP_FILL), (tx + 18, 31))
    text(pnl, (tx + 82, 28), f"{hp}/{hpmax}", f_bold, P["text"])
    for i, (k, have, cap) in enumerate(mana):
        yy = 46 + i * 15
        pnl.alpha_composite(GEM[k], (tx, yy))
        pnl.alpha_composite(bar(60, have / cap, FILL[k]), (tx + 18, yy + 5))
        text(pnl, (tx + 82, yy + 3), f"{have}/{cap}", f_bold, P["text"])
    canvas.alpha_composite(pnl, (x, 6))


def bg_scene(n):
    def key(p):
        tail = p.stem.split("layer")[1]
        return (int("".join(ch for ch in tail if ch.isdigit())), tail)
    canvas = Image.new("RGBA", (320, 180), (0, 0, 0, 255))
    for f in sorted(BGDIR.glob(f"MBG{n} layer*.png"), key=key):
        canvas.alpha_composite(load(f))
    return canvas


# ---------------------------------------------------------------- portraits
blacksmith = crop(load(PORT / "Blacksmith Portrait Pack by Captainskeleto/Blacksmith Portrait.png"), 0, 0, 64, 64, "portrait blacksmith")
knight = crop(load(PORT / "Knight Portrait Pack by Captainskeleto/Knight Portrait.png"), 0, 0, 64, 64, "portrait knight")
wknight = crop(load(PORT / "Women Knight Portrait Pack by Captainskeleto/Women Knight Portrait.png"), 0, 0, 64, 64, "portrait women knight")
mh3 = load(PORT / "Magic Heroes by Captainskeleto 3/Magic Heroes by Captainskeleto 3.png")
thief = crop(mh3, 64, 0, 64, 64, "portrait thief")
seer_orb = crop(mh3, 64, 128, 64, 64, "portrait seer orb")
wizard = crop(load(PORT / "Wise Wizard Portrait Pack by Captainskeleto/Wise Wizard Portrait.png"), 0, 0, 64, 64, "portrait wizard")
pirates = load(PORT / "Pirates Portrait Pack by Captainskeleto/Pirates portrait by captainskeleto Sheet.png")
sapper_a = crop(pirates, 192, 64, 64, 64, "portrait pirate bandana")
sapper_b = crop(pirates, 128, 64, 64, 64, "portrait pirate bald")
h99 = crop(load(ART / "heroes99_portrait/_outputs/PNGTube/rogueish.png"), 0, 0, 48, 48, "portrait heroes99")

# ---------------------------------------------------------------- mock duel (640x360)
mock = bg_scene(7).resize((640, 360), Image.NEAREST)
player_panel(mock, 8, "Mason", blacksmith, 62, 70, [("G", 18, 30), ("Y", 9, 30), ("R", 6, 20), ("B", 3, 20)])
player_panel(mock, 426, "Fencer", knight, 54, 60, [("R", 21, 30), ("Y", 12, 30), ("G", 4, 20), ("B", 7, 20)], mirror=True)
g1, n1 = make_board(11)
g2, n2 = make_board(23, stones=[(5, 2), (6, 2), (7, 2)])
draw_board(mock, 12, 120, g1, n1, cursor_at=(4, 3))
draw_board(mock, 426, 120, g2, n2)

tw = text_w("Turn 7", f_title)
mock.alpha_composite(divider(70, P["rule_lit"]), (320 - tw // 2 - 80, 15))
mock.alpha_composite(divider(70, P["rule_lit"], flip=True), (320 + tw // 2 + 10, 15))
text(mock, (320 - tw // 2, 10), "Turn 7", f_title, P["bright"])

tip = panel(206, 76, P["ink"], P["rule_lit"], shadow=True)
text(tip, (8, 6), "Wall", f_bold, P["bright"])
lines = ["Convert Pattern to Stone.", "Per 10 green held: +1 Stone.", "",
         "Stone: can't be swapped or matched.", "A match next to it cracks it."]
for i, s in enumerate(lines):
    text(tip, (8, 19 + i * 10), s, f_body, P["text"])
mock.alpha_composite(tip, (217, 36))

mason_kit = [("Wall", [("G", 6), ("R", 4)], "hover"), ("Rubble", [("Y", 8), ("B", 4)], "locked"),
             ("Bulwark", [("Y", 5), ("G", 3)], "ready"), ("Quarry", [("G", 4), ("B", 4)], "ready")]
fencer_kit = [("Edge", [("R", 6), ("G", 3)], "locked"), ("Lunge", [("R", 5), ("Y", 4)], "locked"),
              ("Riposte", [("Y", 5), ("B", 4)], "locked"), ("Feint", [("Y", 6), ("G", 4)], "locked")]
for i, (n, cost, st) in enumerate(mason_kit):
    mock.alpha_composite(skill_button(n, ICON[n], cost, st, w=100), (217, 122 + i * 44))
for i, (n, cost, st) in enumerate(fencer_kit):
    mock.alpha_composite(skill_button(n, ICON[n], cost, st, w=100), (323, 122 + i * 44))

mock.resize((1920, 1080), Image.NEAREST).save(OUT / "mock_duel_3x.png")
mock.resize((1280, 720), Image.NEAREST).save(OUT / "mock_duel_2x.png")

# ---------------------------------------------------------------- component sheet (600 wide, 3x)
W, H = 600, 560
sheet = Image.new("RGBA", (W, H), P["panel"])


def label(xy, s, font=None, ink=None):
    text(sheet, xy, s, font or f_bold, ink or P["text"])


def on_cell(piece, marked=False, bg=None):
    if marked:
        s = marked_cell()
    else:
        s = Image.new("RGBA", (24, 24), bg or P["panel"])
    s.alpha_composite(piece, (4, 4))
    return s


text(sheet, (8, 4), "Gem duel: art direction, round 2", f_title, P["bright"])
label((8, 26), "Kenney plain rule (015) and fade divider on flat fills. Raven gems and icons.", f_body)

y = 44
label((8, y), "Gem set B")
for i, k in enumerate(["R", "B", "G", "Y", "S"]):
    sheet.alpha_composite(on_cell(GEM[k], bg=cell_bg(0, i)), (8 + i * 24, y + 12))
label((150, y), "Marks")
lock_cell = on_cell(GEM["B"], marked=True)
lock_cell.alpha_composite(PADLOCK_S, (14, 12))
fuse_cell = on_cell(BOMB, marked=True)
text(fuse_cell, (15, 13), "3", f_bold, P["bright"])
for i, (n, cell) in enumerate([("Stone", on_cell(STONE, marked=True)), ("Lock", lock_cell),
                               ("Fuse 3", fuse_cell), ("Fog", on_cell(CLOUD, marked=True))]):
    sheet.alpha_composite(cell, (150 + i * 50, y + 12))
    label((150 + i * 50, y + 38), n, f_body)
label((360, y), "Cursor")
cc = on_cell(GEM["R"], bg=P["raised"])
cc.alpha_composite(cursor(), (0, 0))
sheet.alpha_composite(cc, (360, y + 12))
label((420, y), "Bars")
sheet.alpha_composite(HEART, (420, y + 10))
sheet.alpha_composite(bar(60, 0.8, HP_FILL), (438, y + 15))
for i, k in enumerate("GY"):
    sheet.alpha_composite(GEM[k], (420, y + 26 + i * 15))
    sheet.alpha_composite(bar(60, 0.6 - 0.3 * i, FILL[k]), (438, y + 31 + i * 15))
sheet.alpha_composite(RUNE, (500, y + 41))
label((518, y + 44), "Hex", f_body)

y = 112
label((8, y), "Skill button: ready, hover, can't cast")
for i, st in enumerate(["ready", "hover", "locked"]):
    sheet.alpha_composite(skill_button("Wall", ICON["Wall"], [("G", 6), ("R", 4)], st), (8 + i * 106, y + 12))
label((336, y), "Keyword icons")
for i, n in enumerate(["Guard", "Ward", "Daze", "Extra turn", "Strike"]):
    sheet.alpha_composite(ICON[n], (336 + i * 56, y + 14))
    label((336 + i * 56, y + 34), n, f_body)
sheet.alpha_composite(HOURGLASS, (336, y + 48))
label((352, y + 49), "Cooldown", f_body)

y = 176
label((8, y), "Hover panel and turn label")
tip2 = panel(180, 46, P["ink"], P["rule_lit"], shadow=True)
text(tip2, (8, 6), "Fuse 3", f_bold, P["bright"])
text(tip2, (8, 19), "Match it to defuse it. At 0 it", f_body, P["text"])
text(tip2, (8, 28), "deals 6 damage.", f_body, P["text"])
sheet.alpha_composite(tip2, (8, y + 12))
tw = text_w("Turn 7", f_title)
sheet.alpha_composite(divider(60, P["rule_lit"]), (226, y + 21))
text(sheet, (296, y + 16), "Turn 7", f_title, P["bright"])
sheet.alpha_composite(divider(60, P["rule_lit"], flip=True), (306 + tw, y + 21))

y = 236
label((8, y), "Skill icons (launch kits)")
for i, n in enumerate(["Wall", "Rubble", "Bulwark", "Quarry", "Edge", "Lunge", "Riposte", "Feint", "Plant"]):
    sheet.alpha_composite(ICON[n], (8 + i * 64, y + 14))
    label((8 + i * 64, y + 32), n, f_body)

y = 282
label((8, y), "Portraits (Captainskeleto 64x64; last one Heroes99 48x48)")
ports = [("Mason", blacksmith), ("Fencer", knight), ("Fencer alt", wknight), ("Thief", thief),
         ("Seer", wizard), ("Seer alt", seer_orb), ("Sapper", sapper_a), ("Sapper alt", sapper_b)]
for i, (n, p) in enumerate(ports):
    sheet.alpha_composite(portrait_frame(p), (8 + i * 74, y + 12))
    label((8 + i * 74, y + 86), n, f_body)

y = 384
sheet.alpha_composite(portrait_frame(h99), (8, y))
label((70, y + 20), "Heroes99 face (animates idle, talk, hurt)", f_body)

y = 446
label((8, y), "Fonts")
text(sheet, (8, y + 14), "Alagard: Mason  Turn 7", f_title, P["bright"])
text(sheet, (200, y + 14), "PixelBastarda: Mason  Turn 7", f_title_b, P["bright"])
text(sheet, (8, y + 38), "Pixeloid Sans 9: Convert Pattern to Stone. Per 10 green held: +1 Stone.", f_body, P["text"])
text(sheet, (8, y + 52), "Pixeloid Bold 9: 62/70  18/30  6G 4R", f_bold, P["text"])

y = 520
label((8, y), "UI palette (all present in the Raven sheets)")
for i, (n, c) in enumerate(P.items()):
    ImageDraw.Draw(sheet).rectangle([8 + i * 58, y + 12, 8 + i * 58 + 14, y + 26], fill=c, outline=P["ink"])
    label((26 + i * 58, y + 15), n, f_body)

sheet.resize((W * 3, H * 3), Image.NEAREST).save(OUT / "art_sheet.png")

# ---------------------------------------------------------------- checks
print("crops touching their edge (pixels on border):")
for name, w, h, hits in AUDIT:
    if hits and not name.startswith("portrait"):
        print(f"  {name} {w}x{h}: {hits}")
src = set()
for img in [gems_sheet, spells, states]:
    src |= {c[:3] for c in img.get_flattened_data() if c[3] == 255}
drawn = {c[:3] for c in P.values()}
for k in "RBGY":
    drawn |= {c[:3] for c in FILL[k]}
drawn |= {c[:3] for c in HP_FILL}
off = drawn - src - {c[:3] for c in gui.get_flattened_data() if c[3] == 255}
print("drawn colours not in the Raven sheets:", sorted("#%02x%02x%02x" % c for c in off) or "none")
print("written:", OUT / "art_sheet.png", OUT / "mock_duel_3x.png", OUT / "mock_duel_2x.png")
