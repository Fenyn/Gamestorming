"""Crop a region of a sheet and enlarge it with nearest-neighbour, with a 16 px grid.

usage: python zoom.py <png> <x0,y0,x1,y1> <scale> <out.png> [grid]
"""
import sys
from PIL import Image, ImageDraw

src, region, scale, out = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4]
grid = int(sys.argv[5]) if len(sys.argv) > 5 else 16
x0, y0, x1, y1 = (int(v) for v in region.split(","))
img = Image.open(src).convert("RGBA").crop((x0, y0, x1, y1))
bg = Image.new("RGBA", img.size, (60, 80, 90, 255))
bg.alpha_composite(img)
big = bg.resize((img.width * scale, img.height * scale), Image.NEAREST)
if grid:
    d = ImageDraw.Draw(big)
    for gx in range(0, img.width + 1, grid):
        d.line([(gx * scale, 0), (gx * scale, big.height)], fill=(255, 255, 255, 60))
        d.text((gx * scale + 2, 2), str(x0 + gx), fill=(255, 255, 0, 255))
    for gy in range(0, img.height + 1, grid):
        d.line([(0, gy * scale), (big.width, gy * scale)], fill=(255, 255, 255, 60))
        d.text((2, gy * scale + 2), str(y0 + gy), fill=(255, 255, 0, 255))
big.save(out)
print(out, big.size)
