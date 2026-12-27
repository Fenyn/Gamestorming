"""The loaf's picture for the Key Items page: the loaf the Player hands over, on the page's 28 x 20 grid, two pixels to a cell.
Run from the project folder: python tools/art/lower_ward/key_bread.py [out.png]"""
import sys
from PIL import Image

PALETTE = {".": None, "a": "efe0b8", "b": "d9ae6a", "c": "b07a3c", "d": "7d4e26"}
WIDTH, HEIGHT, CELL = 28, 20, 2
ROWS = [
    "........aaaaaabb........",
    ".....aaaaaaaaabbbb......",
    "...bbaaaabbbaaaabbbb....",
    "..bbaaaabbccbbaaabbbbb..",
    ".bbbaaabbccccbbaaabbbbc.",
    ".bbbaaabccbbccbbaabbbcc.",
    "bbbbbabccbbbbccbbabbbccc",
    "bbbbccccbbbbbbcccccccccc",
    "bbcccccccbbbbccccccccccd",
    "cccccccccccccccccccccddd",
    ".ccccccccccccccccccdddd.",
    "..cccccccccccccccddddd..",
    "....ddddddddddddddddd...",
    "......dddddddddddd......",
]


def draw():
    picture = Image.new("RGBA", (WIDTH, HEIGHT))
    left, top = (WIDTH - len(ROWS[0])) // 2, (HEIGHT - len(ROWS)) // 2
    for y, row in enumerate(ROWS):
        assert len(row) == len(ROWS[0]), y
        for x, key in enumerate(row):
            if PALETTE[key]:
                picture.putpixel((left + x, top + y), tuple(bytes.fromhex(PALETTE[key])) + (255,))
    return picture.resize((WIDTH * CELL, HEIGHT * CELL), Image.NEAREST)


if __name__ == "__main__":
    draw().save(sys.argv[1] if len(sys.argv) > 1 else "assets/ui/party/key_bread.png")
