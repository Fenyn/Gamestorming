"""Contact sheet of portrait sheets that might hold an alchemist for the Sapper."""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(r"F:\UnityNVME\Art\Sprites\Portraits")
OUT = Path(__file__).with_name("sapper_candidates.png")
SHEETS = [
    ("Herbalist (Ultimate)", ROOT / "Ultimate Portrait Pack V1.0/Herbalist women portrait (Cael)/Herbalist women portrait Sheet.png"),
    ("Magic Heroes 1", ROOT / "Magic Heroes by Captainskeleto 1/Magic Heroes by Captainskeleto 1.png"),
    ("Magic Heroes 2", ROOT / "Magic Heroes by Captainskeleto 2/Magic Heroes by Captainskeleto 2.png"),
    ("Magic Heroes 3", ROOT / "Magic Heroes by Captainskeleto 3/Magic Heroes by Captainskeleto 3.png"),
    ("Merchant", ROOT / "Merchant Portrait Pack by Captainskolot/portrait merchant.png"),
]
SCALE = 2
BG = (38, 43, 68, 255)


def load(path):
    if path.is_dir():
        sheets = sorted(p for p in path.glob("*.png") if not p.stem[-1].isdigit())
        path = sheets[0]
    return Image.open(path).convert("RGBA")


tiles = []
for label, path in SHEETS:
    img = load(path)
    tiles.append((label, img.resize((img.width * SCALE, img.height * SCALE), Image.NEAREST)))

cols = 3
cell_w = max(t.width for _, t in tiles) + 16
cell_h = max(t.height for _, t in tiles) + 28
rows = (len(tiles) + cols - 1) // cols
sheet = Image.new("RGBA", (cell_w * cols, cell_h * rows), BG)
draw = ImageDraw.Draw(sheet)
for i, (label, tile) in enumerate(tiles):
    x, y = (i % cols) * cell_w + 8, (i // cols) * cell_h + 4
    draw.text((x, y), label, fill=(199, 220, 208, 255))
    sheet.alpha_composite(tile, (x, y + 18))
sheet.save(OUT)
print(OUT, sheet.size)
