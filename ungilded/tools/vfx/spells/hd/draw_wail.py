"""Draws the wailing face into free cell 39 of assets/sprites/fx/spell_glyphs.png (a 16 x 16 picture at two pixels each).
Run from the ungilded folder, then build_glyphs.gd. Index . is clear; every other index is a colour of the mask in cell 33."""
from PIL import Image

PALETTE = {"#": "#06060b", "a": "#14131c", "b": "#181425", "c": "#3d3c49", "d": "#778189", "e": "#9ba6ae", "f": "#b8c6cf", "g": "#e0e9ee"}
FACE = [
    "....bbbbbbb.....",
    "...bbfggggebb...",
    "..bbfggggggfdb..",
    "..bfggggggggeb..",
    ".bbgbbgggbbgebb.",
    ".bfb##bgb##bfdb.",
    ".bfb##bgb##bfdb.",
    ".bffbbfgfbbfedb.",
    ".bbfffgggfffdbb.",
    "..bfffbbbbffdb..",
    "..bffb####bedb..",
    "..bbeb####bdbb..",
    "...beb####bdb...",
    "...bbeb##bdbb...",
    "....bbeffdbb....",
    ".....bbbbbb.....",
]
CELL, SIZE = 39, 32
PATH = "assets/sprites/fx/spell_glyphs.png"

atlas = Image.open(PATH).convert("RGBA")
left, top = CELL % 8 * SIZE, CELL // 8 * SIZE
for y, row in enumerate(FACE):
    assert len(row) == 16, (y, len(row))
    for x, index in enumerate(row):
        colour = (0, 0, 0, 0) if index == "." else tuple(bytes.fromhex(PALETTE[index][1:])) + (255,)
        for step in range(4):
            atlas.putpixel((left + x * 2 + step % 2, top + y * 2 + step // 2), colour)
drawn = {pixel[:3] for _, pixel in atlas.crop((left, top, left + SIZE, top + SIZE)).getcolors() if pixel[3]}
assert drawn <= {tuple(bytes.fromhex(value[1:])) for value in PALETTE.values()}
atlas.save(PATH)
