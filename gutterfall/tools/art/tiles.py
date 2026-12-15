"""Contact strip of chosen 16 px tiles from a 16-column sheet, enlarged, labelled with tile index.

usage: python tiles.py <sheet.png> <out.png> <scale> <spec> [tile=16] [cols=16]
spec is a comma list of tile indices or ranges, for example 320-335,344,356
A path ending in a folder of separated files can also be given as <dir>/fa{n}.png; then
spec lists file numbers.
"""
import sys
from PIL import Image, ImageDraw

src, out, scale, spec = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4]
tile = int(sys.argv[5]) if len(sys.argv) > 5 else 16
per_row = int(sys.argv[6]) if len(sys.argv) > 6 else 16

ids = []
for part in spec.split(","):
    if "-" in part:
        a, b = part.split("-")
        ids.extend(range(int(a), int(b) + 1))
    else:
        ids.append(int(part))

single = "{n}" in src
sheet = None if single else Image.open(src).convert("RGBA")


def get(i):
    if single:
        return Image.open(src.replace("{n}", str(i))).convert("RGBA")
    cols = sheet.width // tile
    x, y = (i % cols) * tile, (i // cols) * tile
    return sheet.crop((x, y, x + tile, y + tile))


cell = tile * scale
cw, ch = cell + 6, cell + 16
rows = (len(ids) + per_row - 1) // per_row
img = Image.new("RGBA", (min(len(ids), per_row) * cw, rows * ch), (20, 20, 28, 255))
d = ImageDraw.Draw(img)
for k, i in enumerate(ids):
    x, y = (k % per_row) * cw, (k // per_row) * ch
    t = get(i)
    d.rectangle([x, y, x + cell - 1, y + cell - 1], fill=(60, 80, 90, 255))
    img.alpha_composite(t.resize((t.width * scale, t.height * scale), Image.NEAREST), (x, y))
    for g in range(0, cell + 1, scale * 4):
        d.point([(x + g, y + cell)], fill=(120, 120, 120, 255))
    d.text((x + 2, y + cell + 2), str(i), fill=(255, 230, 80, 255))
assert img.width < 1900 and img.height < 1900, img.size
img.save(out)
print(out, img.size)
