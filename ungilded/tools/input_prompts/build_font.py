"""Builds assets/fonts/input_prompts/InputPrompts.ttf from Kenney's Input Prompts Pixel sheet (CC0).

One font pixel is 204 units, the grid of Pixeloid Sans, so a button lines up with the text beside it.
A glyph holds one colour and takes the colour of its label. Run from ungilded/. The order of GLYPHS is
the order of PadGlyph in scripts/input/PadGlyphs.cs.
"""
import sys
from PIL import Image
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

SHEET = "tools/input_prompts/tilemap_packed.png"
OUT = "assets/fonts/input_prompts/InputPrompts.ttf"
FIRST = 0xE900
CELL, EM, ASCENT, DESCENT = 204, 1836, 1836, -408
COLUMNS = 34
CAP_MIDDLE = 3.5
GAP = 1

# The four PlayStation shapes are cut out of the plain disc; the sheet has none.
SHAPES = {
    "cross": ["#....#", ".#..#.", "..##..", "..##..", ".#..#.", "#....#"],
    "circle": ["..##..", ".#..#.", "#....#", "#....#", ".#..#.", "..##.."],
    "square": ["######", "#....#", "#....#", "#....#", "#....#", "######"],
    "triangle": ["..##..", "..##..", ".#..#.", ".#..#.", "#....#", "######"],
}
DISC = 12
GLYPHS = [
    ("A", 13), ("B", 14), ("X", 15), ("Y", 16),
    ("Cross", "cross"), ("Circle", "circle"), ("Square", "square"), ("Triangle", "triangle"),
    ("Lb", 553), ("Rb", 554), ("Lt", 559), ("Rt", 560),
    ("L1", 631), ("R1", 632), ("L2", 629), ("R2", 630),
    ("L", 627), ("R", 628), ("Zl", 625), ("Zr", 626),
    ("Menu", 617), ("View", 616), ("Options", 768), ("Create", 769), ("Plus", 685), ("Minus", 684),
    ("LeftStick", 416), ("RightStick", 484), ("LeftStickPress", (424, 416)), ("RightStickPress", (492, 484)), ("DPad", 34),
]


def tile(sheet, index):
    x0, y0 = index % COLUMNS * 16, index // COLUMNS * 16
    kinds = []
    for y in range(16):
        row = []
        for x in range(16):
            r, g, b, a = sheet.getpixel((x0 + x, y0 + y))
            light = (3 * r + 6 * g + b) // 10
            row.append("." if a == 0 or light < 100 else "o" if light < 180 else "#")
        kinds.append(row)
    return kinds


def mask(sheet, source):
    if isinstance(source, tuple):
        # The arrow above a pressed stick runs into its letter, so the lower half comes from the plain stick.
        return mask(sheet, source[0])[:6] + mask(sheet, source[1])[6:]
    if isinstance(source, str):
        grid = [[c != "." for c in row] for row in tile(sheet, DISC)]
        for y, row in enumerate(SHAPES[source]):
            for x, c in enumerate(row):
                if c == "#":
                    grid[5 + y][5 + x] = False
        return grid
    kinds = tile(sheet, source)
    grid = [[c == "#" for c in row] for row in kinds]
    # A mid-grey patch is the button's shaded edge when it touches the outline, and a letter when it does not.
    seen = set()
    for y in range(16):
        for x in range(16):
            if kinds[y][x] != "o" or (x, y) in seen:
                continue
            patch, stack, edge = [], [(x, y)], False
            seen.add((x, y))
            while stack:
                cx, cy = stack.pop()
                patch.append((cx, cy))
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    kind = kinds[ny][nx] if 0 <= nx < 16 and 0 <= ny < 16 else "."
                    if kind == ".":
                        edge = True
                    elif kind == "o" and (nx, ny) not in seen:
                        seen.add((nx, ny))
                        stack.append((nx, ny))
            if edge:
                for px, py in patch:
                    grid[py][px] = True
    return grid


def outlines(grid):
    """Closed paths round the filled pixels, clockwise, with holes the other way."""
    def full(x, y):
        return 0 <= x < 16 and 0 <= y < 16 and grid[y][x]
    steps = {}
    for y in range(16):
        for x in range(16):
            if not full(x, y):
                continue
            if not full(x, y - 1): steps.setdefault((x, y), []).append((x + 1, y))
            if not full(x + 1, y): steps.setdefault((x + 1, y), []).append((x + 1, y + 1))
            if not full(x, y + 1): steps.setdefault((x + 1, y + 1), []).append((x, y + 1))
            if not full(x - 1, y): steps.setdefault((x, y + 1), []).append((x, y))
    paths = []
    while steps:
        start = next(iter(steps))
        path, at, heading = [], start, None
        while True:
            options = steps[at]
            pick = options[0]
            if len(options) > 1 and heading:
                right = (-heading[1], heading[0])
                pick = next((o for o in options if (o[0] - at[0], o[1] - at[1]) == right), pick)
            options.remove(pick)
            if not options:
                del steps[at]
            turn = (pick[0] - at[0], pick[1] - at[1])
            if turn != heading:
                path.append(at)
            heading, at = turn, pick
            if at == start:
                break
        paths.append(path)
    return paths


def main():
    sheet = Image.open(SHEET).convert("RGBA")
    order, cmap, glyphs, metrics = [".notdef"], {}, {}, {}
    pen = TTGlyphPen(None)
    glyphs[".notdef"], metrics[".notdef"] = pen.glyph(), (EM, 0)
    for number, (name, source) in enumerate(GLYPHS):
        grid = mask(sheet, source)
        xs = [x for x in range(16) if any(grid[y][x] for y in range(16))]
        ys = [y for y in range(16) if any(grid[y])]
        left, top, height = xs[0], ys[0], ys[-1] - ys[0] + 1
        rise = round(CAP_MIDDLE + height / 2 + 0.01)
        pen = TTGlyphPen(None)
        for path in outlines(grid):
            points = [((x - left) * CELL, (rise - (y - top)) * CELL) for x, y in path]
            pen.moveTo(points[0])
            for point in points[1:]:
                pen.lineTo(point)
            pen.closePath()
        order.append(name)
        cmap[FIRST + number] = name
        glyphs[name] = pen.glyph()
        metrics[name] = ((xs[-1] - left + 1 + GAP) * CELL, 0)
        if "-v" in sys.argv:
            print(name, xs[-1] - left + 1, "x", height)
            print("\n".join("".join("#" if c else "." for c in row) for row in grid))
    font = FontBuilder(EM, isTTF=True)
    font.setupGlyphOrder(order)
    font.setupCharacterMap(cmap)
    font.setupGlyf(glyphs)
    font.setupHorizontalMetrics(metrics)
    font.setupHorizontalHeader(ascent=ASCENT, descent=DESCENT)
    font.setupNameTable({"familyName": "Input Prompts", "styleName": "Regular", "licenseDescription": "CC0, from Kenney Input Prompts Pixel"})
    font.setupOS2(sTypoAscender=ASCENT, sTypoDescender=DESCENT, usWinAscent=ASCENT, usWinDescent=-DESCENT)
    font.setupPost()
    font.save(OUT)


main()
