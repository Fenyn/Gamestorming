"""Import the sprites that mark climb exits and interactables on a field screen: a wooden ladder,
a dark arched stair mouth, a broken hole in the floor, a closed chest and a sluice lever. All come
from Winlu's Fantasy Dungeon tileset (see assets/sprites/CREDITS.md). Run from anywhere:

    python tools/art/import_field_props.py

Then run a Godot --import pass so the new files get .import files.

- ladder: a straight crop. Its baked drop shadow (alpha 107) is cleared, as the torch's glow is in
  import_sewer.py; the 3D light casts the real shadow.
- ladder_top: the ladder's top rows, the rails that stick up out of a floor hatch. Its bottom row
  is cut by the crop, so the edge check gets one clear row added under it.
- stair_mouth: the arched wall niche from the A5 sheet. Only the arch and a stone frame are kept,
  the frame lifted in brightness; the niche's back wall is darkened into an opening, with three
  steps (a lit nosing and a tread each, widening toward the front) at its foot.
- floor_hole: the dark break in a broken floor tile of the A5 sheet. Only its dark pixels are kept,
  and it is stretched in height, since the sheet draws it foreshortened for a 3/4 view and the
  dressing lays it flat on the floor.
- chest and sluice_lever: the first frame of the iron-bound chest and of the wall lever, from the
  character sheets, baked shadow cleared, with one clear pixel added round each.
- brazier_0..2: the three frames of the burning fire bowl, the same way. A torch whose wall every
  view cuts becomes this brazier on the floor in front of the wall.

Every crop is checked: no pixel with alpha above 0 may touch the crop edge.
"""
import pathlib
import sys

from PIL import Image

PROJECT = pathlib.Path(__file__).resolve().parents[2]
SPRITE_OUT = PROJECT / "assets/sprites/decor/sewer"
DUNGEON = pathlib.Path("F:/UnityNVME/Art/Sprites/Winlu/Winlu Fantasy Dungeon/tilesets")
CHARACTERS = pathlib.Path("F:/UnityNVME/Art/Sprites/Winlu/Winlu Fantasy Dungeon/characters")

# Single frames of character sheets: (sheet, crop box). The box may touch the frame's own edge, so
# a clear pixel is added round each.
FRAMES = {
    "chest": (CHARACTERS / "!Fantasy_chest.png", (0, 31, 46, 71)),
    "sluice_lever": (CHARACTERS / "!Fantasy_switches2.png", (3, 18, 44, 71)),
    # The fire bowl, three flicker frames in one box each so they stay aligned.
    "brazier_0": (CHARACTERS / "!Decoration.png", (0, 24, 48, 90)),
    "brazier_1": (CHARACTERS / "!Decoration.png", (48, 24, 96, 90)),
    "brazier_2": (CHARACTERS / "!Decoration.png", (96, 24, 144, 90)),
}

LADDER = (DUNGEON / "Fantasy_Dungeon_C.png", (1, 288, 45, 404))

# The arch niche tile (96 px), and the arch inside it in tile pixels: the straight sides span
# ARCH_X, the round top is a circle about ARCH_CENTRE.
NICHE = (DUNGEON / "Fantasy_Dungeon_A5.png", (288, 576, 384, 672))
ARCH_X = (16, 80)
ARCH_CENTRE = (48, 45)
ARCH_RADIUS = 32
FRAME = 6
# The frame stone is lifted this much so the opening reads as cut stone, not a black slab.
FRAME_LIFT = 1.25
# Brightness kept inside the opening, at its top and at its foot.
OPENING_SHADE = (0.08, 0.2)
# Steps down into the opening: (first row, last row, inset from each side in pixels). Each step's
# first row is its lit nosing, the rest its tread.
STEPS = ((74, 79, 10), (80, 86, 6), (87, 95, 2))
NOSING_SHADE = 1.0
TREAD_SHADE = 0.6

# The dark break in the broken floor tile, the darkness that counts as hole (sum of RGB), and the
# height stretch.
HOLE = (DUNGEON / "Fantasy_Dungeon_A5.png", (288 + 18, 672 + 10, 288 + 74, 672 + 25))
HOLE_DARK = 200
HOLE_STRETCH = 3
# The kept pixels are darkened by this much, so the break reads as a drop and not as a stain.
HOLE_SHADE = 0.45


def edge_clear(image: Image.Image) -> bool:
    alpha = image.getchannel("A")
    w, h = image.size
    border = [alpha.getpixel((x, 0)) for x in range(w)] + [alpha.getpixel((x, h - 1)) for x in range(w)]
    border += [alpha.getpixel((0, y)) for y in range(h)] + [alpha.getpixel((w - 1, y)) for y in range(h)]
    return max(border) == 0


def ladder() -> Image.Image:
    sheet, box = LADDER
    crop = Image.open(sheet).convert("RGBA").crop(box)
    crop.putalpha(crop.getchannel("A").point(lambda v: v if v >= 200 else 0))
    return crop


# Rows of the ladder kept for the rails that stick up out of a floor hatch: the rail tops and two
# rungs.
LADDER_TOP_ROWS = 34


def ladder_top() -> Image.Image:
    full = ladder()
    top = full.crop((0, 0, full.width, LADDER_TOP_ROWS))
    out = Image.new("RGBA", (top.width, top.height + 1), (0, 0, 0, 0))
    out.paste(top, (0, 0))
    return out


def in_arch(x: int, y: int, grow: int) -> bool:
    cx, cy = ARCH_CENTRE
    if ARCH_X[0] - grow <= x < ARCH_X[1] + grow and y >= cy:
        return True
    return (x - cx) ** 2 + (y - cy) ** 2 <= (ARCH_RADIUS + grow) ** 2


def stair_mouth() -> Image.Image:
    sheet, box = NICHE
    tile = Image.open(sheet).convert("RGBA").crop(box)
    w, h = tile.size
    # One clear column and row on every side, so the frame never touches the edge.
    out = Image.new("RGBA", (w + 2, h + 2), (0, 0, 0, 0))
    top = ARCH_CENTRE[1] - ARCH_RADIUS
    for y in range(h):
        for x in range(w):
            if not in_arch(x, y, FRAME):
                continue
            r, g, b, a = tile.getpixel((x, y))
            if in_arch(x, y, 0):
                t = (y - top) / max(1, h - 1 - top)
                k = OPENING_SHADE[0] + (OPENING_SHADE[1] - OPENING_SHADE[0]) * t
                for first, last, inset in STEPS:
                    if first <= y <= last and ARCH_X[0] + inset <= x < ARCH_X[1] - inset:
                        k = NOSING_SHADE if y == first else TREAD_SHADE
            else:
                k = FRAME_LIFT
            r, g, b = min(255, int(r * k)), min(255, int(g * k)), min(255, int(b * k))
            out.putpixel((x + 1, y + 1), (r, g, b, a))
    # The frame reaches the tile's foot; one clear row under it.
    return out


def floor_hole() -> Image.Image:
    sheet, box = HOLE
    crop = Image.open(sheet).convert("RGBA").crop(box)
    w, h = crop.size
    out = Image.new("RGBA", (w + 2, h + 2), (0, 0, 0, 0))
    for y in range(h):
        for x in range(w):
            r, g, b, a = crop.getpixel((x, y))
            if r + g + b < HOLE_DARK:
                out.putpixel((x + 1, y + 1), (int(r * HOLE_SHADE), int(g * HOLE_SHADE), int(b * HOLE_SHADE), a))
    return out.resize((out.width, out.height * HOLE_STRETCH), Image.NEAREST)


def frame(sheet: pathlib.Path, box) -> Image.Image:
    crop = Image.open(sheet).convert("RGBA").crop(box)
    crop.putalpha(crop.getchannel("A").point(lambda v: v if v >= 200 else 0))
    out = Image.new("RGBA", (crop.width + 2, crop.height + 2), (0, 0, 0, 0))
    out.paste(crop, (1, 1))
    return out


def main() -> int:
    SPRITE_OUT.mkdir(parents=True, exist_ok=True)
    failures = []
    images = [("ladder", ladder()), ("ladder_top", ladder_top()), ("stair_mouth", stair_mouth()), ("floor_hole", floor_hole())]
    images += [(name, frame(sheet, box)) for name, (sheet, box) in FRAMES.items()]
    for name, image in images:
        if not edge_clear(image):
            failures.append(f"{name}: an opaque pixel touches the crop edge")
        image.save(SPRITE_OUT / f"{name}.png")
        print(f"{name}: {image.size[0]}x{image.size[1]}")
    for line in failures:
        print("FAIL", line)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
