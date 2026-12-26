"""The washhouse's own atlas: the rooms' atlas, with cloth, suds, wicker and copper from the ward's other atlases in its empty part.

    python tools/art/lower_ward/rooms/draw_wash_atlas.py

Nothing is painted here, so the room keeps the ward's colours. Writes wash_atlas.png and wash_regions.json.
"""
import json
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parent
WARD = HERE.parent
TAKE = {
    "timber": ["linen", "kettle", "copper"],
    "street": ["suds", "wash_cloth", "wet"],
    "household": ["wicker", "wicker_in", "rope", "cord", "coal", "shirt", "mend", "linen_dark", "blue_cloth", "cloth_brick", "green_glaze", "wax", "clay", "wood_in", "steel"],
}
NAME = {("timber", "linen"): "fine", ("timber", "copper"): "copper_pipe", ("household", "clay"): "pot", ("household", "wax"): "soap"}
out = Image.open(HERE / "atlas.png").convert("RGBA")
regions = json.loads((HERE / "regions.json").read_text())
x, y, tall = 64, 256, 64
kits = {k: (Image.open(WARD / k / "atlas.png").convert("RGBA"), json.loads((WARD / k / "regions.json").read_text())) for k in TAKE}
# Tall pieces first, so they pack.
for kit, n in sorted(((k, n) for k, names in TAKE.items() for n in names), key=lambda q: -kits[q[0]][1][q[1]][3]):
    pic, table = kits[kit]
    a, b, w, h = table[n]
    if x + w > 512: x, y, tall = 0, y + tall, 0
    out.paste(pic.crop((a, b, a + w, b + h)), (x, y))
    regions[NAME.get((kit, n), n)] = [x, y, w, h]
    x, tall = x + w, max(tall, h)
assert y + tall <= 512, y + tall
out.save(HERE / "wash_atlas.png")
(HERE / "wash_regions.json").write_text(json.dumps(regions, indent=1), encoding="utf-8", newline="\n")
print("filled to", y + tall, {k: v for k, v in regions.items() if v[1] >= 320})
