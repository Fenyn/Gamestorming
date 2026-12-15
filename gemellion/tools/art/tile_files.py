"""Tile a list of image files side by side at an integer scale, labelled with their index.

usage: python tile_files.py <out.png> <scale> <cols> <file> [<file> ...]
"""
import sys
from PIL import Image, ImageDraw

out, scale, cols = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
files = sys.argv[4:]
imgs = [Image.open(f).convert("RGBA") for f in files]
cw = max(i.width for i in imgs) * scale + 8
ch = max(i.height for i in imgs) * scale + 20
rows = (len(imgs) + cols - 1) // cols
sheet = Image.new("RGBA", (cw * cols, ch * rows), (40, 48, 60, 255))
d = ImageDraw.Draw(sheet)
for n, img in enumerate(imgs):
    x, y = (n % cols) * cw, (n // cols) * ch
    big = img.resize((img.width * scale, img.height * scale), Image.NEAREST)
    sheet.alpha_composite(big, (x + 4, y + 16))
    d.text((x + 4, y + 2), f"{n} {img.width}x{img.height}", fill=(255, 255, 0, 255))
sheet.save(out)
print(out, sheet.size)
