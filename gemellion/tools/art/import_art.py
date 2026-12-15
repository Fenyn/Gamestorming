"""Import Gemellion's art from the user's packs at native pixel size.

usage: python gemellion/tools/art/import_art.py

Every asset is a straight crop or copy: no scaling, no recolouring, no drawing. Coordinates come from
build_sheet.py, the script that built the approved mock. Writes gemellion/assets/**, assets/SOURCES.md,
assets/palette.json, tools/shots/art_manifest.png and tools/shots/mock_target_2x.png.
Exits 1 if an audit fails.
"""
import json
import random
import shutil
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "assets"
SHOTS = ROOT / "tools" / "shots"
ART = Path("F:/UnityNVME/Art")
RAVEN = ART / "Sprites/Raven Megapack"
KENNEY = ART / "Sprites/UI/kenney_fantasy-ui-borders/PNG/Default"
PORT = ART / "Sprites/Portraits"
BGDIR = ART / "Backgrounds/2D Medieval Backgrounds Pack/320x180"

LIC_UNCLEAR = "no licence file in the pack folder, confirm before release"
LIC_CC0 = "clear (CC0)"

# key -> (path under ART, licence)
SOURCES = {
    "gui": ("Sprites/Raven Megapack/Menu, GUI, HUD and UI Kit - Starter Set/Content/Raven Fantasy GUI Starter Set.png", LIC_UNCLEAR),
    "gems": ("Sprites/Raven Megapack/Gems and Jewels/With Outline/16x16.png", LIC_UNCLEAR),
    "spells": ("Sprites/Raven Megapack/Attributes, Skills, Spells and Scores/16x16.png", LIC_UNCLEAR),
    "states": ("Sprites/Raven Megapack/Attributes, Menu and States/Outline/16x16.png", LIC_UNCLEAR),
    "craft": ("Sprites/Raven Megapack/Crafting Materials/16x16.png", LIC_UNCLEAR),
    "magic": ("Sprites/Raven Megapack/Magic and Enchantment Items/16x16.png", LIC_UNCLEAR),
    "general": ("Sprites/Raven Megapack/General Itens and Tools/outline/16x16 outline.png", LIC_UNCLEAR),
    "k_rule": ("Sprites/UI/kenney_fantasy-ui-borders/PNG/Default/Border/panel-border-015.png", LIC_CC0),
    "k_div": ("Sprites/UI/kenney_fantasy-ui-borders/PNG/Default/Divider Fade/divider-fade-002.png", LIC_CC0),
    "blacksmith": ("Sprites/Portraits/Blacksmith Portrait Pack by Captainskeleto/Blacksmith Portrait.png", LIC_UNCLEAR),
    "knight": ("Sprites/Portraits/Knight Portrait Pack by Captainskeleto/Knight Portrait.png", LIC_UNCLEAR),
    "mh3": ("Sprites/Portraits/Magic Heroes by Captainskeleto 3/Magic Heroes by Captainskeleto 3.png", LIC_UNCLEAR),
    "viking": ("Sprites/Portraits/Viking Men Portrait Pack by Captainskeleto/Viking Portrait male.png", LIC_UNCLEAR),
    "alagard": ("Fonts/alagard/alagard.ttf", LIC_UNCLEAR),
}
for _n in range(1, 5):
    SOURCES[f"mbg7_{_n}"] = (f"Backgrounds/2D Medieval Backgrounds Pack/320x180/MBG7 layer{_n}.png", LIC_UNCLEAR)

TILE_SHEETS = {"craft", "spells", "states", "magic", "general"}


def tile(idx):
    return ((idx % 16) * 16, (idx // 16) * 16, 16, 16)


# Gem set B: colour row and shape column as in build_sheet.py (ROW[colour] * 16, SET_B[colour] * 16).
GEM_ROW = {"red": 0, "blue": 4, "green": 6, "yellow": 8}
GEM_COL = {"red": 6, "blue": 9, "green": 10, "yellow": 4}

# (output under assets/, source key, crop rect (x, y, w, h), audited as a single object)
SPEC = []
for _k in ("red", "blue", "green", "yellow"):
    SPEC.append((f"gems/{_k}.png", "gems", (GEM_COL[_k] * 16, GEM_ROW[_k] * 16, 16, 16), True))
SPEC.append(("gems/skull.png", "gems", (8 * 16, 10 * 16, 16, 16), True))
SPEC += [
    ("marks/stone.png", "craft", tile(34), True),
    ("marks/lock.png", "gui", (132, 82, 9, 11), True),
    ("marks/fuse.png", "spells", tile(290), True),
    ("marks/fog.png", "states", tile(49), True),
    ("marks/hex.png", "magic", tile(30), True),
    ("icons/skills/wall.png", "craft", tile(37), True),
    ("icons/skills/rubble.png", "spells", tile(157), True),
    ("icons/skills/bulwark.png", "spells", tile(7), True),
    ("icons/skills/quarry.png", "spells", tile(608), True),
    ("icons/skills/edge.png", "spells", tile(73), True),
    ("icons/skills/lunge.png", "spells", tile(14), True),
    ("icons/skills/riposte.png", "spells", tile(64), True),
    ("icons/skills/feint.png", "spells", tile(67), True),
    ("icons/ui/heart.png", "gui", (0, 96, 16, 16), True),
    ("icons/ui/hourglass.png", "gui", (163, 50, 11, 11), True),
    ("icons/ui/ward.png", "states", tile(113), True),
    ("icons/ui/daze.png", "states", tile(30), True),
    # Keyword icons (task I1), picked from contact sheets of the four sheets the design doc names.
    # Stone, Lock, Fuse, Guard, Riposte, Daze and Cooldown reuse the crops above.
    ("icons/keywords/convert.png", "spells", tile(202), True),
    ("icons/keywords/harvest.png", "spells", tile(634), True),
    ("icons/keywords/shatter.png", "spells", tile(167), True),
    ("icons/keywords/strike.png", "spells", tile(6), True),
    ("icons/keywords/extra_turn.png", "states", tile(31), True),
    ("icons/keywords/hold.png", "general", tile(155), True),
    ("icons/keywords/per_held.png", "states", tile(93), True),
    ("icons/keywords/lasts.png", "general", tile(50), True),
    ("icons/keywords/surge.png", "spells", tile(448), True),
    ("ui/panel_border.png", "k_rule", None, False),
    ("ui/divider_fade.png", "k_div", None, False),
    ("portraits/mason.png", "blacksmith", (0, 0, 64, 64), False),
    ("portraits/fencer.png", "knight", (0, 0, 64, 64), False),
    ("portraits/thief.png", "mh3", (64, 0, 64, 64), False),
    ("portraits/sapper.png", "viking", (192, 128, 64, 64), False),
]
# Expression frames: the numbered PNGs in the pack folders equal the sheet frames in reading order.
for _i in range(9):
    SPEC.append((f"portraits/mason_{_i + 1}.png", "blacksmith", ((_i % 3) * 64, (_i // 3) * 64, 64, 64), False))
for _i in range(12):
    SPEC.append((f"portraits/fencer_{_i + 1}.png", "knight", ((_i % 4) * 64, (_i // 4) * 64, 64, 64), False))
for _n in range(1, 5):
    SPEC.append((f"backdrops/duel_{_n}.png", f"mbg7_{_n}", None, False))

# Outputs that are meant to touch their own edge: whole-frame art, not single objects.
EDGE_EXEMPT = "ui/ portraits/ backdrops/"

# Authored 16 px tiles whose art fills the whole tile, so it meets the tile edge in this many opaque
# pixels. Pinned: the audit fails if a count changes. All of these are build_sheet.py's approved picks.
EDGE_OK = {
    "marks/fuse.png": 5, "icons/skills/wall.png": 4, "icons/skills/rubble.png": 4,
    "icons/skills/bulwark.png": 12, "icons/skills/quarry.png": 20, "icons/skills/edge.png": 26,
    "icons/skills/lunge.png": 3, "icons/skills/riposte.png": 12, "icons/skills/feint.png": 11,
    "icons/keywords/harvest.png": 1, "icons/keywords/shatter.png": 12,
}


def hx(h):
    return (int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), 255)


UI_PALETTE = {
    "ink": "#181425", "panel": "#262b44", "raised": "#323353", "hover": "#484a77", "mark": "#3e3546",
    "rule_dim": "#625565", "rule": "#7f708a", "rule_lit": "#9babb2", "text": "#c7dcd0", "bright": "#ffffff",
}
P = {k: hx(v) for k, v in UI_PALETTE.items()}
NINE_MARGIN = 4


def load(p):
    return Image.open(p).convert("RGBA")


def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def tones(art):
    """Light, mid and dark fill colours from an icon's own commonest colours (as in build_sheet.py)."""
    counts = {}
    for c in art.get_flattened_data():
        if c[3] == 255:
            counts[c[:3]] = counts.get(c[:3], 0) + 1
    ranked = [c for c in sorted(counts, key=lambda c: -counts[c]) if 40 < lum(c) < 240][:3]
    ranked.sort(key=lum, reverse=True)
    while len(ranked) < 3:
        ranked.append(ranked[-1])
    return [c + (255,) for c in ranked]


def opaque_set(img):
    return {c for c in img.get_flattened_data() if c[3] > 0}


# ---------------------------------------------------------------- import and audits
def run_import():
    failures = []
    imgs = {}
    for key, (rel, _) in SOURCES.items():
        if key != "alagard":
            imgs[key] = load(ART / rel)
    colour_cache = {}
    rows = []
    print("crop audit (opaque pixels on the edge of single-object crops):")
    for out, key, rect, single in SPEC:
        src = imgs[key]
        if rect is None:
            rect = (0, 0, src.width, src.height)
        x, y, w, h = rect
        crop = src.crop((x, y, x + w, y + h))
        dest = ASSETS / out
        dest.parent.mkdir(parents=True, exist_ok=True)
        crop.save(dest)
        back = load(dest)
        px = back.load()
        if single:
            edge = [(i, 0) for i in range(w)] + [(i, h - 1) for i in range(w)]
            edge += [(0, j) for j in range(h)] + [(w - 1, j) for j in range(h)]
            hits = sum(1 for e in set(edge) if px[e][3] > 0)
            if hits != EDGE_OK.get(out, 0):
                failures.append(f"edge: {out} has {hits} opaque edge pixels, expected {EDGE_OK.get(out, 0)}")
                print(f"  FAIL {out}: {hits}")
            elif hits:
                print(f"  listed exception {out}: {hits}")
        elif not out.startswith(tuple(EDGE_EXEMPT.split())):
            failures.append(f"{out} is not a single object and not on the exempt list")
        if back.size != (w, h):
            failures.append(f"size: {out} is {back.size}, source crop is {(w, h)}")
        if back.tobytes() != crop.tobytes():
            failures.append(f"pixels: {out} differs from its source crop")
        if single:
            if key not in colour_cache:
                colour_cache[key] = opaque_set(src)
            extra = opaque_set(back) - colour_cache[key]
            if extra:
                failures.append(f"colour: {out} has {len(extra)} colours not in its source sheet")
        rows.append((out, key, rect, back.size))
    print("  done" if not any(f.startswith("edge") for f in failures) else "  see failures")
    print("size audit: every output matches its source crop size:", "yes" if not any(f.startswith("size") for f in failures) else "NO")
    print("pixel audit: every output equals its source crop:", "yes" if not any(f.startswith("pixels") for f in failures) else "NO")
    print("colour audit: gem, mark and icon colours all exist in their own source sheet:",
          "yes" if not any(f.startswith("colour") for f in failures) else "NO")

    shutil.copyfile(ART / SOURCES["alagard"][0], ASSETS / "fonts/alagard.ttf")
    return rows, imgs, failures


def write_palette():
    gem = {k: load(ASSETS / f"gems/{k}.png") for k in GEM_ROW}
    heart = load(ASSETS / "icons/ui/heart.png")

    def four(t):
        l, m, d = t
        return ["#%02x%02x%02x" % c[:3] for c in (l, m, m, d)]

    data = {
        "ui": UI_PALETTE,
        "fill_tones": {**{k: four(tones(gem[k])) for k in GEM_ROW}, "hp": four(tones(heart))},
        "nine_slice_margin": NINE_MARGIN,
    }
    (ASSETS / "palette.json").write_text(json.dumps(data, indent="\t") + "\n", encoding="utf-8", newline="\n")
    return data


def write_sources(rows):
    lines = ["# Art sources", "",
             "Every file here is a native-size crop or copy from the packs under `F:\\UnityNVME\\Art`. Nothing is scaled, recoloured or drawn. "
             "`tools/art/import_art.py` rewrites the whole folder.", "",
             "Panel border 9-slice margin: 4 px on all sides (the mock used `nine(..., 4)` on `ui/panel_border.png`). "
             "Both Kenney files are white line art and are tinted in the engine with UI palette colours only.", "",
             "Crop rectangles are x, y, width, height in the source image. Tile sheets are 16 columns of 16 px tiles, counted from 0.", "",
             "| Output | Source | Crop | Licence |", "|---|---|---|---|"]
    for out, key, rect, size in rows:
        rel, lic = SOURCES[key]
        x, y, w, h = rect
        if key in TILE_SHEETS:
            crop = f"tile {(y // 16) * 16 + x // 16} ({x}, {y}, {w}, {h})"
        elif key.startswith("mbg7") or key.startswith("k_"):
            crop = f"whole file {w}x{h}"
        else:
            crop = f"({x}, {y}, {w}, {h})"
        lines.append(f"| `{out}` | `{rel}` | {crop} | {lic} |")
    lines.append(f"| `fonts/alagard.ttf` | `{SOURCES['alagard'][0]}` | whole file | {SOURCES['alagard'][1]} |")
    lines.append("| `fonts/PixeloidSans.ttf`, `PixeloidSans-Bold.ttf` | `Fonts/Pixeloid_Font_1_0/TrueType (.ttf)/` | whole file | clear (OFL), see `fonts/Pixeloid_License.txt` |")
    lines += ["", "Portrait frames `mason_N` and `fencer_N` are the numbered single-frame PNGs of the Blacksmith and Knight packs, "
              "which equal the sheet frames in reading order; `mason.png` and `fencer.png` are frame 1.",
              "The backdrop layers are MBG7 layer1 to layer4 in back-to-front order. The mock drew them in that order on black and enlarged the result 2x to 640x360, with no dimming.", ""]
    (ASSETS / "SOURCES.md").write_text("\n".join(lines), encoding="utf-8", newline="\n")


# ---------------------------------------------------------------- fonts for review images
f_title = f_body = f_bold = None


def load_fonts():
    global f_title, f_body, f_bold
    f_title = ImageFont.truetype(str(ASSETS / "fonts/alagard.ttf"), 16)
    f_body = ImageFont.truetype(str(ASSETS / "fonts/PixeloidSans.ttf"), 9)
    f_bold = ImageFont.truetype(str(ASSETS / "fonts/PixeloidSans-Bold.ttf"), 9)


def text(img, xy, s, font, colour):
    d = ImageDraw.Draw(img)
    d.fontmode = "1"
    d.text(xy, s, font=font, fill=colour)


def text_w(s, font):
    return int(font.getlength(s))


def A(rel):
    return load(ASSETS / rel)


# ---------------------------------------------------------------- manifest image
def write_manifest(rows):
    S = 3
    groups = {}
    for out, key, rect, size in rows:
        folder = out.rsplit("/", 1)[0]
        groups.setdefault(folder, []).append(out)
    W = 1880
    cells = []
    y = 6
    sheet_h = 2000
    canvas = Image.new("RGBA", (W, sheet_h), P["panel"])
    for folder, files in groups.items():
        text(canvas, (6, y), folder + ("  (shown at 1x)" if folder == "backdrops" else ""), f_bold, P["bright"])
        y += 14
        x, row_h = 6, 0
        for f in files:
            img = A(f)
            s = 1 if folder == "backdrops" else S
            im = img.resize((img.width * s, img.height * s), Image.NEAREST)
            name = f.rsplit("/", 1)[1]
            cw = max(im.width, text_w(name, f_body)) + 10
            if x + cw > W:
                x, y = 6, y + row_h
                row_h = 0
            bg = Image.new("RGBA", im.size, P["raised"])
            bg.alpha_composite(im)
            canvas.alpha_composite(bg, (x, y))
            text(canvas, (x, y + im.height + 2), name, f_body, P["text"])
            row_h = max(row_h, im.height + 16)
            x += cw
        y += row_h + 8
    canvas.crop((0, 0, W, y)).save(SHOTS / "art_manifest.png")
    print("manifest image", W, "x", y)


# ---------------------------------------------------------------- mock target
def tint(white_art, colour):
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


def build_mock(pal):
    K_RULE = A("ui/panel_border.png")
    K_DIV = A("ui/divider_fade.png")
    GEM = {"R": A("gems/red.png"), "B": A("gems/blue.png"), "G": A("gems/green.png"),
           "Y": A("gems/yellow.png"), "S": A("gems/skull.png")}
    ICON = {n: A(f"icons/skills/{n.lower()}.png") for n in
            ["Wall", "Rubble", "Bulwark", "Quarry", "Edge", "Lunge", "Riposte", "Feint"]}
    HEART = A("icons/ui/heart.png")
    STONE, PADLOCK, BOMB = A("marks/stone.png"), A("marks/lock.png"), A("marks/fuse.png")
    key_of = {"R": "red", "B": "blue", "G": "green", "Y": "yellow"}
    FILL = {k: [hx(c) for c in pal["fill_tones"][key_of[k]]] for k in "RBGY"}
    HP_FILL = [hx(c) for c in pal["fill_tones"]["hp"]]

    def panel(w, h, fill, rule, inset=0, shadow=False):
        out = Image.new("RGBA", (w + (2 if shadow else 0), h + (2 if shadow else 0)), (0, 0, 0, 0))
        d = ImageDraw.Draw(out)
        if shadow:
            d.rectangle([2, 2, w + 1, h + 1], fill=P["ink"])
        d.rectangle([0, 0, w - 1, h - 1], fill=fill)
        if rule:
            out.alpha_composite(nine(tint(K_RULE, rule), w - 2 * inset, h - 2 * inset, NINE_MARGIN), (inset, inset))
        return out

    def cursor(size=24):
        return nine(tint(K_RULE, P["bright"]), size, size, NINE_MARGIN)

    def divider(width, colour, flip=False):
        d = tint(K_DIV, colour)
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
            for row, colour in zip(range(1, 5), fill_tones):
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

    def make_board(seed):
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
        nxt = [rng.choices(kinds, weights)[0] for _ in range(8)]
        return g, nxt

    def digit(cell, n):
        text(cell, (3, 1), str(n), f_bold, P["bright"])

    def draw_board(canvas, x, y, grid, nxt, marks, cursor_at=None):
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
                m = marks.get((r, c))
                if m is None:
                    d.rectangle([cx, cy, cx + 23, cy + 23], fill=cell_bg(r, c))
                    frame.alpha_composite(GEM[k], (cx + 4, cy + 4))
                    continue
                cell = marked_cell()
                if m[0] == "stone":
                    cell.alpha_composite(STONE, (4, 4))
                    digit(cell, m[1])
                else:
                    cell.alpha_composite(GEM[k], (4, 4))
                    if m[0] == "lock":
                        cell.alpha_composite(PADLOCK, (14, 12))
                    else:
                        cell.alpha_composite(BOMB, (9, 7))
                    digit(cell, m[1])
                frame.alpha_composite(cell, (cx, cy))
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

    back = Image.new("RGBA", (320, 180), (0, 0, 0, 255))
    for n in range(1, 5):
        back.alpha_composite(A(f"backdrops/duel_{n}.png"))
    mock = back.resize((640, 360), Image.NEAREST)
    player_panel(mock, 8, "Mason", A("portraits/mason.png"), 62, 70, [("G", 18, 30), ("Y", 9, 30), ("R", 6, 20), ("B", 3, 20)])
    player_panel(mock, 426, "Fencer", A("portraits/fencer.png"), 54, 60, [("R", 21, 30), ("Y", 12, 30), ("G", 4, 20), ("B", 7, 20)], mirror=True)
    g1, n1 = make_board(11)
    g2, n2 = make_board(23)
    marks1 = {(2, 5): ("lock", 2), (6, 6): ("fuse", 3)}
    marks2 = {(5, 2): ("stone", 2), (6, 2): ("stone", 2), (7, 2): ("stone", 2), (1, 4): ("lock", 1), (3, 6): ("fuse", 2)}
    draw_board(mock, 12, 120, g1, n1, marks1, cursor_at=(4, 3))
    draw_board(mock, 426, 120, g2, n2, marks2)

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
        mock.alpha_composite(skill_button(n, ICON[n], cost, st), (217, 122 + i * 44))
    for i, (n, cost, st) in enumerate(fencer_kit):
        mock.alpha_composite(skill_button(n, ICON[n], cost, st), (323, 122 + i * 44))
    mock.resize((1280, 720), Image.NEAREST).save(SHOTS / "mock_target_2x.png")


def main():
    SHOTS.mkdir(parents=True, exist_ok=True)
    rows, imgs, failures = run_import()
    load_fonts()
    pal = write_palette()
    write_sources(rows)
    write_manifest(rows)
    build_mock(pal)
    print(len(rows), "files written under", ASSETS)
    if failures:
        print("AUDIT FAILED:")
        for f in failures:
            print("  ", f)
        sys.exit(1)
    print("all audits passed")


main()
