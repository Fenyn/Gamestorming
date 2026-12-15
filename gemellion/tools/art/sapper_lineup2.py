"""Sapper finalists, round 2: grounded faces for an Alchemy Guild champion, at 4x."""
from pathlib import Path
from PIL import Image, ImageDraw

PORT = Path(r"F:\UnityNVME\Art\Sprites\Portraits")
OUT = Path(__file__).with_name("sapper_lineup2.png")
SCALE = 4
BG = (38, 43, 68, 255)
TEXT = (199, 220, 208, 255)

VIKING = "Viking Men Portrait Pack by Captainskeleto/Viking Portrait male.png"
SOLDIER = "Soldier Men Pack by Captainskeleto/Soldier Men by Captainskeleto.png"


def crop(rel, x=0, y=0):
    img = Image.open(PORT / rel).convert("RGBA").crop((x, y, x + 64, y + 64))
    return img.resize((64 * SCALE, 64 * SCALE), Image.NEAREST)


rows = [
    ("Launch line-up", [
        ("Mason", crop("Blacksmith Portrait Pack by Captainskeleto/Blacksmith Portrait.png")),
        ("Fencer", crop("Knight Portrait Pack by Captainskeleto/Knight Portrait.png")),
        ("Thief", crop("Magic Heroes by Captainskeleto 3/Magic Heroes by Captainskeleto 3.png", 64, 0)),
    ]),
    ("Sapper candidates", [
        ("E  old villager (12 faces)", crop("Old Villager Portrait by Captainskeleto/Old Villager Portrait.png")),
        ("F  black hair, red (12 faces)", crop("Women Black Hair Portrait by Captainskolot/women black hair portrait.png")),
        ("G  viking pack x192 y128", crop(VIKING, 192, 128)),
        ("H  viking pack x256 y128", crop(VIKING, 256, 128)),
    ]),
    ("", [
        ("I  viking pack x128 y128", crop(VIKING, 128, 128)),
        ("J  viking pack hood x256 y64", crop(VIKING, 256, 64)),
        ("K  soldier pack cap x192 y64", crop(SOLDIER, 192, 64)),
        ("L  village elder (6 faces)", crop("Ultimate Portrait Pack V1.0/Village Elder/" + next(
            p.name for p in sorted((PORT / "Ultimate Portrait Pack V1.0/Village Elder").glob("*1.png"))))),
    ]),
]

cell_w, cell_h = 64 * SCALE + 24, 64 * SCALE + 34
sheet = Image.new("RGBA", (cell_w * 4 + 8, cell_h * len(rows) + 8), BG)
draw = ImageDraw.Draw(sheet)
for r, (title, items) in enumerate(rows):
    y0 = r * cell_h + 4
    draw.text((8, y0), title, fill=TEXT)
    for c, (label, img) in enumerate(items):
        x = 8 + c * cell_w
        draw.text((x, y0 + 12), label, fill=TEXT)
        sheet.alpha_composite(img, (x, y0 + 26))
sheet.save(OUT)
print(OUT, sheet.size)
