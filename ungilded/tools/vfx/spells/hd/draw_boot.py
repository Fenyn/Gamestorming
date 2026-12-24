"""Draws the iron boot into free cell 20 of assets/sprites/fx/spell_glyphs.png (a 16 x 16 picture at two pixels each).
Run from the ungilded folder, then build_glyphs.gd. Index . is clear."""
from PIL import Image

PALETTE = {"a": "#14131c", "b": "#2b2a38", "c": "#444658", "d": "#6b7186", "e": "#9ba6b8", "f": "#dfe7ee", "r": "#5e1620", "s": "#8f2a2c"}
BOOT = [
    "...aaaaaaa......",
    "...arsssra......",
    "...arsssra......",
    "...aaaaaaa......",
    "...abcdeda......",
    "...abccdea......",
    "...abccdea......",
    "...abccdeaa.....",
    "...abbccdeeaa...",
    "..aabbccddeeeaa.",
    "..abbbcccddeefea",
    "..abbbbcccddeefa",
    "..aabbbbccccddea",
    "..aaaaaaaaaaaaaa",
    "..afeaafeaafeaaa",
    "...a..a..a..a...",
]
CELL, SIZE = 20, 32
PATH = "assets/sprites/fx/spell_glyphs.png"

atlas = Image.open(PATH).convert("RGBA")
left, top = CELL % 8 * SIZE, CELL // 8 * SIZE
for y, row in enumerate(BOOT):
    assert len(row) == 16, (y, len(row))
    for x, index in enumerate(row):
        colour = (0, 0, 0, 0) if index == "." else tuple(bytes.fromhex(PALETTE[index][1:])) + (255,)
        for step in range(4):
            atlas.putpixel((left + x * 2 + step % 2, top + y * 2 + step // 2), colour)
drawn = {pixel[:3] for _, pixel in atlas.crop((left, top, left + SIZE, top + SIZE)).getcolors() if pixel[3]}
assert drawn <= {tuple(bytes.fromhex(value[1:])) for value in PALETTE.values()}
atlas.save(PATH)
