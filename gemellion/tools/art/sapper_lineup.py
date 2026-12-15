"""Sapper portrait finalists at 4x beside the other launch portraits."""
from pathlib import Path
from PIL import Image, ImageDraw

PORT = Path(r"F:\UnityNVME\Art\Sprites\Portraits")
OUT = Path(__file__).with_name("sapper_lineup.png")
SCALE = 4
BG = (38, 43, 68, 255)
TEXT = (199, 220, 208, 255)


def crop(rel, x, y):
    img = Image.open(PORT / rel).convert("RGBA").crop((x, y, x + 64, y + 64))
    return img.resize((64 * SCALE, 64 * SCALE), Image.NEAREST)


MH1 = "Magic Heroes by Captainskeleto 1/Magic Heroes by Captainskeleto 1.png"
MH2 = "Magic Heroes by Captainskeleto 2/Magic Heroes by Captainskeleto 2.png"
MH3 = "Magic Heroes by Captainskeleto 3/Magic Heroes by Captainskeleto 3.png"
HERB = "Ultimate Portrait Pack V1.0/Herbalist women portrait (Cael)/Herbalist women portrait Sheet.png"
rows = [
    ("Launch line-up", [
        ("Mason", crop("Blacksmith Portrait Pack by Captainskeleto/Blacksmith Portrait.png", 0, 0)),
        ("Fencer", crop("Knight Portrait Pack by Captainskeleto/Knight Portrait.png", 0, 0)),
        ("Thief", crop(MH3, 64, 0)),
        ("Sapper now: pirate", crop("Pirates Portrait Pack by Captainskeleto/Pirates portrait by captainskeleto Sheet.png", 192, 64)),
    ]),
    ("Sapper candidates", [
        ("A  fire mage (MH2 x192 y0)", crop(MH2, 192, 0)),
        ("B  herbalist (Ultimate, 6 faces)", crop(HERB, 0, 0)),
        ("C  skull-hat witch (MH2 x0 y64)", crop(MH2, 0, 64)),
        ("D  monk in red (MH1 x0 y64)", crop(MH1, 0, 64)),
    ]),
]

cell_w, cell_h = 64 * SCALE + 24, 64 * SCALE + 24
sheet = Image.new("RGBA", (cell_w * 4 + 8, (cell_h + 20) * len(rows) + 8), BG)
draw = ImageDraw.Draw(sheet)
for r, (title, items) in enumerate(rows):
    y0 = r * (cell_h + 20) + 4
    draw.text((8, y0), title, fill=TEXT)
    for c, (label, img) in enumerate(items):
        x = 8 + c * cell_w
        draw.text((x, y0 + 14), label, fill=TEXT)
        sheet.alpha_composite(img, (x, y0 + 28))
sheet.save(OUT)
print(OUT, sheet.size)
