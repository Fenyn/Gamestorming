"""Draw the hand lantern of the party, the Cleric's old one: an 11x12 squat iron lantern with a dent in its side, a ring at the
top centre and a dull flame.

Writes assets/sprites/decor/lantern.png and lantern_out.png (the same cage with dark glass and no flame)
at 1x and checks every pixel against PALETTE.
Run from the ungilded folder: python tools/art/draw_lantern.py
"""
import sys
from pathlib import Path
from PIL import Image

# "." is transparent. The colours and the rows are those of the lantern in the Cleric's clips
# (design/story-characters/opening/round3/lantern.py, OLD), so it is the same thing in every hand.
PALETTE = {
    ".": (0, 0, 0, 0),
    "0": (0x30, 0x2D, 0x29, 0xFF),
    "1": (0x45, 0x41, 0x3A, 0xFF),
    "b": (0x52, 0x3B, 0x2B, 0xFF),
    "c": (0x7D, 0x56, 0x38, 0xFF),
    "D": (0xD9, 0x72, 0x2B, 0xFF),
    "a": (0xF2, 0xB8, 0x4B, 0xFF),
    "3": (0x72, 0x75, 0x75, 0xFF),
}

ROWS = [
    "....111....",
    "...1...1...",
    "....1.1....",
    "..0000000..",
    ".011111100.",
    "00000000000",
    ".0bcDDcb00.",
    ".0cDDDDc10.",
    ".0cDaDDc10.",
    ".0bcDDcb0..",
    ".001111100.",
    "..0000000..",
]

# The glass with no flame behind it: dark, with a grey glint across the upper left.
OUT_ROWS = ROWS[:6] + [
    ".001311000.",
    ".003111010.",
    ".001111010.",
    ".00111100..",
] + ROWS[10:]

FOLDER = Path(__file__).resolve().parents[2] / "assets" / "sprites" / "decor"
SPRITES = {FOLDER / "lantern.png": ROWS, FOLDER / "lantern_out.png": OUT_ROWS}


def draw(path: Path, rows: list) -> int:
    width = len(rows[0])
    image = Image.new("RGBA", (width, len(rows)))
    for y, row in enumerate(rows):
        assert len(row) == width, f"row {y} is {len(row)} wide"
        for x, index in enumerate(row):
            image.putpixel((x, y), PALETTE[index])
    image.save(path)

    allowed = set(PALETTE.values())
    used = Image.open(path).convert("RGBA").getcolors(maxcolors=4096)
    stray = {c for _, c in used if c not in allowed}
    if stray:
        print(f"FAIL off-palette colours: {sorted(stray)}")
        return 1
    print(f"OK {path} {image.size}")
    return 0


def main() -> int:
    return max(draw(path, rows) for path, rows in SPRITES.items())


if __name__ == "__main__":
    sys.exit(main())
