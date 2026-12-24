"""Broken armor mark: a sleeved mail shirt torn across the body, the lower piece slipped to the right. The shape is our own, typed below by hand
on a 22x22 grid without tracing any icon. It keeps the size, margins and two colours of the other condition icons.
Writes the 512 px source icon and the 22 px tile, and stops if either holds a colour outside its list."""
from pathlib import Path
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "assets/ui/conditions"
CELLS, CELL, MARGIN = 22, 22, 14
ROWS = """
......................
...#####......#####...
..#######....#######..
.#########..#########.
.####################.
.####################.
.####.##########.####.
.####.##########.####.
.####.##########.####.
......##########......
......########........
......########..###...
......#####....####...
......######..#####...
......###....######...
......#....########...
.........##########...
.......############...
.......############...
......#############...
......................
......................
""".split()
CLEAR, FILL, RIM = "#00000000", "#222034", "#dbe3f2"
TILE = {"accent": "#e6dcc6", "ink": "#0e1215", "recess": "#141a1f"}


def rgba(code):
    return tuple(int(code[i:i + 2], 16) for i in range(1, len(code), 2)) + ((255,) if len(code) == 7 else ())


def touches(x, y):
    return any(0 <= x + a < CELLS and 0 <= y + b < CELLS and ROWS[y + b][x + a] == "#" for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))


def check(image, allowed):
    extra = {c for _, c in image.getcolors()} - {rgba(c) for c in allowed}
    assert not extra, f"colours outside the list: {extra}"


assert len(ROWS) == CELLS and all(len(r) == CELLS for r in ROWS), [len(r) for r in ROWS]
source = Image.new("RGBA", (512, 512), rgba(CLEAR))
tile = Image.new("RGBA", (CELLS, CELLS), rgba(TILE["recess"]))
for y in range(CELLS):
    for x in range(CELLS):
        filled = ROWS[y][x] == "#"
        if not filled and not touches(x, y):
            continue
        left, top = MARGIN + CELL * x, MARGIN + CELL * y
        source.paste(rgba(FILL if filled else RIM), (left, top, left + CELL, top + CELL))
        tile.putpixel((x, y), rgba(TILE["accent" if filled else "ink"]))
check(source, (CLEAR, FILL, RIM))
check(tile, TILE.values())
source.save(OUT / "brokenarmor.png")
tile.save(OUT / "tiles/brokenarmor.png")
