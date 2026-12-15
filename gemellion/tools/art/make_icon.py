"""Build the project icon from the Raven gem sheet (set B) on the UI palette.

Composed on a 32x32 grid at native pixel size, then scaled 4x with nearest-neighbour to 128x128.
Colours drawn by this script, all from the UI palette in the design doc section 14:
ink #181425, panel #262b44, raised #323353, rule #7f708a. Everything else is pack pixels.

usage: python make_icon.py [variant]     variants: board (default), twin, pair, single
       python make_icon.py --sheet <png>  writes every variant side by side for review
"""
import sys
from pathlib import Path
from PIL import Image

GEMS = Path("F:/UnityNVME/Art/Sprites/Raven Megapack/Gems and Jewels/With Outline/16x16.png")
OUT = Path(__file__).resolve().parents[2] / "icon.png"
INK, PANEL, RAISED, RULE = (24, 20, 37, 255), (38, 43, 68, 255), (50, 51, 83, 255), (127, 112, 138, 255)
ROW = {"R": 0, "B": 4, "G": 6, "Y": 8, "S": 10}
COL = {"R": 6, "B": 9, "G": 10, "Y": 4, "S": 8}
SCALE = 4


def gem(sheet, key):
    x, y = COL[key] * 16, ROW[key] * 16
    c = sheet.crop((x, y, x + 16, y + 16))
    px = c.load()
    edge = [px[i, j][3] for i in range(16) for j in (0, 15)] + [px[i, j][3] for j in range(16) for i in (0, 15)]
    return c, sum(1 for a in edge if a > 0)


def frame(checker):
    img = Image.new("RGBA", (32, 32), PANEL)
    px = img.load()
    if checker:
        for y in range(32):
            for x in range(32):
                if (x // 16 + y // 16) % 2 == 1:
                    px[x, y] = RAISED
    for i in range(32):
        for x, y in ((i, 0), (i, 31), (0, i), (31, i)):
            px[x, y] = INK
    for i in range(1, 31):
        for x, y in ((i, 1), (i, 30), (1, i), (30, i)):
            px[x, y] = RULE
    return img


def build(variant, sheet):
    if variant == "board":
        img = frame(True)
        for key, pos in (("R", (0, 0)), ("B", (16, 0)), ("Y", (0, 16)), ("G", (16, 16))):
            g, _ = gem(sheet, key)
            img.alpha_composite(g, pos)
    elif variant == "twin":
        img = frame(False)
        for key, pos in (("B", (4, 4)), ("R", (12, 12))):
            g, _ = gem(sheet, key)
            img.alpha_composite(g, pos)
    elif variant == "pair":
        img = frame(False)
        g, _ = gem(sheet, "Y")
        img.alpha_composite(g, (3, 8))
        img.alpha_composite(g.transpose(Image.FLIP_LEFT_RIGHT), (13, 8))
    elif variant == "single":
        img = frame(False)
        g, _ = gem(sheet, "Y")
        img.alpha_composite(g, (8, 8))
    else:
        sys.exit(f"unknown variant {variant}")
    return img.resize((32 * SCALE, 32 * SCALE), Image.NEAREST)


def main():
    sheet = Image.open(GEMS).convert("RGBA")
    for key in COL:
        _, opaque_edge = gem(sheet, key)
        print(f"crop {key}: {opaque_edge} opaque edge pixels")
    args = sys.argv[1:]
    if args and args[0] == "--sheet":
        names = ["board", "twin", "pair", "single"]
        out = Image.new("RGBA", (len(names) * 136 + 8, 144), INK)
        for i, n in enumerate(names):
            out.alpha_composite(build(n, sheet), (8 + i * 136, 8))
        out.save(args[1])
        print(args[1], out.size, names)
        return
    variant = args[0] if args else "board"
    build(variant, sheet).save(OUT)
    print(OUT, variant)


main()
