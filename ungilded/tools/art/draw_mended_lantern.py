"""Draw the lantern the Father mended, as the Player carries it to the court: 9x19, slim and square, a peaked roof, brass edges.

Writes assets/sprites/decor/lantern_mended.png at 1x. Then run tools/art/sprite_normals.py on it.
Run from the ungilded folder: python tools/art/draw_mended_lantern.py
"""
from pathlib import Path
from PIL import Image

# "." is transparent. The colours and the rows are those of the lantern in the Player's clips
# (design/story-characters/opening/round3/lantern.py, NEW), so it is the same thing in every hand.
PALETTE = ["302D29", "45413A", "7D4E26", "B07A3C", "E8C98A", "C98F4A", "A3B0B6", "C3D0CE", "FFF1B8", "FFFAEB"]
ROWS = ["...545...", "..5...2..", "..5...2..", "...542...", "....4....", "...101...", "...101...", "..11100..", "..15150..", ".1111000.",
        "455555532", ".1677760.", ".1678760.", ".1689860.", ".1699860.", ".1689860.", ".1778760.", "455555532", ".5.....2."]

image = Image.new("RGBA", (len(ROWS[0]), len(ROWS)))
for y, row in enumerate(ROWS):
    assert len(row) == image.width, f"row {y} is {len(row)} wide"
    for x, index in enumerate(row):
        if index != ".":
            image.putpixel((x, y), (*bytes.fromhex(PALETTE[int(index)]), 255))
image.save(Path(__file__).resolve().parents[2] / "assets" / "sprites" / "decor" / "lantern_mended.png")
