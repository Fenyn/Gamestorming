"""Draws the 16x16 badge of a weapon without a shot: a crossbow from above under the red bar of blinded.png.
The outline, the wood and the bar have its colours. Usage, from the ungilded folder: python tools/art/draw_unloaded_badge.py"""
from pathlib import Path

from PIL import Image

HOME = Path("assets/ui/conditions/pixel/own")
COLORS = {".": "#00000000", "k": "#2e1c2c", "s": "#b4c2c4", "d": "#6c7c84", "w": "#d07d64", "b": "#a65238", "r": "#ff3838", "R": "#cb1e31"}
ROWS = """
......kkkk......
...kkksssskkk...
..kssskwwksssk..
.kssddkwwkddssk.
.ksdkdkwwkdkdsk.
kssk.kdwwdk.kssk
ksk...kwwk...ksk
kskddddwwddddksk
.k....kwbk....k.
......kwbk......
......kwbk......
......kwbk......
.....kwwbbk.....
.....kwwbbk.....
.....kwbbbk.....
......kkkk......
""".split()


def rgba(text):
    text = text.lstrip("#")
    return tuple(int(text[i:i + 2], 16) for i in range(0, 6, 2)) + ((int(text[6:], 16),) if len(text) > 6 else (255,))


image = Image.new("RGBA", (16, 16))
for y, row in enumerate(ROWS):
    assert len(row) == 16, row
    for x, key in enumerate(row):
        image.putpixel((x, y), rgba(COLORS[key]))
for i in range(15):
    for x, key in ((i, "k"), (i + 1, "r"), (i + 2, "R"), (i + 3, "k")):
        if x < 16 and 0 <= 14 - i < 16:
            image.putpixel((x, 14 - i), rgba(COLORS[key]))
image.save(HOME / "unloaded.png")
