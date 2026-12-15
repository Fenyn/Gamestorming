"""Stack each MBG scene's 320x180 layers (layer1 at the back) and tile all scenes.

usage: python bg_composites.py <layers_dir> <out_dir>
"""
import re
import sys
from pathlib import Path
from PIL import Image, ImageDraw

src, out = Path(sys.argv[1]), Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)
scenes = {}
for f in src.glob("MBG* layer*.png"):
    m = re.match(r"MBG(\d+) layer(\d+)([a-z]?)\.png", f.name)
    if m:
        scenes.setdefault(int(m.group(1)), []).append((int(m.group(2)), m.group(3), f))
tiles = []
for n in sorted(scenes):
    layers = sorted(scenes[n])
    canvas = Image.new("RGBA", (320, 180), (0, 0, 0, 255))
    for _, _, f in layers:
        canvas.alpha_composite(Image.open(f).convert("RGBA"))
    canvas.save(out / f"MBG{n}.png")
    tiles.append((n, canvas))
cols = 4
sheet = Image.new("RGBA", (cols * 324, ((len(tiles) + cols - 1) // cols) * 196), (30, 30, 30, 255))
d = ImageDraw.Draw(sheet)
for i, (n, img) in enumerate(tiles):
    x, y = (i % cols) * 324, (i // cols) * 196
    sheet.alpha_composite(img, (x + 2, y + 14))
    d.text((x + 2, y + 1), f"MBG{n}", fill=(255, 255, 0, 255))
sheet.save(out / "all.png")
print(out / "all.png", sheet.size)
