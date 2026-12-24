"""Draws a gravestone and a fat larva (stretched, bunched) into free cells 21 to 23 of assets/sprites/fx/spell_glyphs.png
(16 x 16 pictures at two pixels each). Run from the ungilded folder, then build_glyphs.gd. Index . is clear."""
from PIL import Image

PALETTE = {"a": "#17131f", "b": "#35304a", "c": "#5a5672", "d": "#8a8aa4", "e": "#c3c6d6", "m": "#3c6b4a",
    "k": "#2a1512", "n": "#7a4a38", "o": "#b98a62", "p": "#e6c795", "q": "#fff2d0", "r": "#8f1f24"}
PICTURES = {
    21: [
        "................",
        ".....aaaaaa.....",
        "...aaddeeedaa...",
        "..aaddccccdeda..",
        "..adcceeeeccea..",
        ".aadceeeeeecdaa.",
        ".abdceaeeaecdda.",
        ".abdceaeeaeccba.",
        ".abdcceeeecbbda.",
        ".abdcceaeaccbda.",
        ".abdcccccbcccda.",
        ".abdcaaaaaaccda.",
        ".abdccccccbccda.",
        ".abmcaaaaccbmda.",
        ".ammmcccccmmmma.",
        "aaaaaaaaaaaaaaaa",
    ],
    22: [
        "................",
        "................",
        "................",
        "................",
        "................",
        "......kkkkk.....",
        "...kkkqpqpqkk...",
        "..kqpkqpkqpkqk..",
        ".kqqpkqpkqpkqpk.",
        ".kqpokpokpokpork",
        "kqppokpokpokorrk",
        "koponkonkonkokrk",
        ".kooknnknnknkrk.",
        "..kkkkkkkkkkkk..",
        "................",
        "................",
    ],
    23: [
        "................",
        "................",
        "................",
        ".....kkkkk......",
        "....kqpkqpk.....",
        "...kqppkqppk....",
        "...kkkkkpkkkk...",
        "..kqpkokookqpk..",
        "..kqpoknnkpokk..",
        ".kkkkknkkkkkqpk.",
        ".kqppkk.kkpoprk.",
        "kqppok...kpokrrk",
        "koponkk...kkorrk",
        ".kkkk.......kkk.",
        "................",
        "................",
    ],
}
SIZE = 32
PATH = "assets/sprites/fx/spell_glyphs.png"

atlas = Image.open(PATH).convert("RGBA")
for cell, rows in PICTURES.items():
    left, top = cell % 8 * SIZE, cell // 8 * SIZE
    assert len(rows) == 16, cell
    for y, row in enumerate(rows):
        assert len(row) == 16, (cell, y, len(row))
        for x, index in enumerate(row):
            colour = (0, 0, 0, 0) if index == "." else tuple(bytes.fromhex(PALETTE[index][1:])) + (255,)
            for step in range(4):
                atlas.putpixel((left + x * 2 + step % 2, top + y * 2 + step // 2), colour)
    drawn = {pixel[:3] for _, pixel in atlas.crop((left, top, left + SIZE, top + SIZE)).getcolors() if pixel[3]}
    assert drawn <= {tuple(bytes.fromhex(value[1:])) for value in PALETTE.values()}
atlas.save(PATH)
