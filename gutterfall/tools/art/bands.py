"""Cut a 16-column icon sheet into viewing bands, enlarged with nearest-neighbour.

Each band holds two slabs of rows side by side. Every row is labelled with its first tile index.
usage: python bands.py <sheet.png> <out_dir> <prefix> [scale=2] [rows_per_slab=34] [tile=16]
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw

src = Path(sys.argv[1])
out = Path(sys.argv[2])
prefix = sys.argv[3]
scale = int(sys.argv[4]) if len(sys.argv) > 4 else 2
rows_per_slab = int(sys.argv[5]) if len(sys.argv) > 5 else 34
tile = int(sys.argv[6]) if len(sys.argv) > 6 else 16

BG = (60, 80, 90, 255)
GRID = (95, 115, 125, 255)
LABEL = (255, 230, 80, 255)
GUTTER = 44

sheet = Image.open(src).convert("RGBA")
cols = sheet.width // tile
rows = sheet.height // tile
cell = tile * scale
slab_w = GUTTER + cols * cell
out.mkdir(parents=True, exist_ok=True)

band = 0
r0 = 0
while r0 < rows:
    slabs = []
    for s in range(2):
        a = r0 + s * rows_per_slab
        b = min(a + rows_per_slab, rows)
        if a < b:
            slabs.append((a, b))
    w = slab_w * len(slabs) + 8 * (len(slabs) - 1)
    h = rows_per_slab * cell
    img = Image.new("RGBA", (w, h), (20, 20, 28, 255))
    d = ImageDraw.Draw(img)
    for s, (a, b) in enumerate(slabs):
        ox = s * (slab_w + 8)
        for r in range(a, b):
            y = (r - a) * cell
            d.rectangle([ox, y, ox + slab_w - 1, y + cell - 1], fill=BG)
            part = sheet.crop((0, r * tile, cols * tile, (r + 1) * tile))
            part = part.resize((cols * cell, cell), Image.NEAREST)
            img.alpha_composite(part, (ox + GUTTER, y))
            d.text((ox + 2, y + cell // 2 - 5), str(r * cols), fill=LABEL)
            d.line([(ox, y + cell - 1), (ox + slab_w - 1, y + cell - 1)], fill=GRID)
        for c in range(cols + 1):
            x = ox + GUTTER + c * cell
            d.line([(x, 0), (x, (b - a) * cell)], fill=GRID)
    assert img.width < 1900 and img.height < 1900, img.size
    name = out / f"{prefix}_{band:02d}_t{r0 * cols}.png"
    img.save(name)
    print(name, img.size)
    band += 1
    r0 += rows_per_slab * 2
