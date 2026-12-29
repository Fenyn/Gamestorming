"""Farm toolbar icons. Cropped from Clockwork Raven's "Icons Premium" sheet (bought, F:/UnityNVME/Art/Sprites/Raven Megapack),
drawn three times as large. A seed icon is the pack's pouch with its crop over the corner. Hoe, scythe, pickaxe, sun and moon are ours, on the sheet's
grid and colours: the pack has no whole hoe, scythe or two-pointed pick."""
from pathlib import Path
from PIL import Image

SHEET = Path("F:/UnityNVME/Art/Sprites/Raven Megapack/Icons Premium/Full Spritesheet/16x16.png")
# The rod and the fish are single pictures of the pack's "Fishing and Sea" set.
SEA = Path("F:/UnityNVME/Art/Sprites/Raven Megapack/Fishing and Sea/16x16")
OUT = Path(__file__).resolve().parents[2] / "assets/icons/homestead"
BIG = 3
PICKS = {"watering_can": (135, 13), "axe": (279, 8), "iron_axe": (279, 15),
         "turnip": (130, 0), "carrot": (145, 12), "potato": (142, 2), "coin": (23, 2),
         "wood": (41, 10), "stone": (54, 2), "iron": (31, 12), "herbs": (79, 0), "rare_herbs": (80, 0), "hardwood": (43, 10), "resin": (57, 2), "apple": (141, 2), "egg": (143, 3), "duck_egg": (143, 4),
         "wild_berries": (143, 2), "field_mushroom": (130, 11), "wild_leek": (130, 6), "clay": (30, 1), "grave_goods": (11, 11),
         "turnip_soup": (142, 9), "carrot_stew": (145, 1), "farm_breakfast": (150, 11), "apple_pie": (139, 4)}
SEA_PICKS = {"fishing_rod": 1, "fish_roach": 25, "fish_perch": 32, "fish_trout": 27, "fish_carp": 31, "fish_eel": 39, "fish_pike": 26,
             "lure_worm": 6, "lure_popper": 70, "lure_minnow": 68}
SEEDS = ("turnip", "carrot", "potato")
POUCH = (16, 5)

COLOURS = {".": (0, 0, 0, 0), "o": (46, 26, 46, 255), "y": (255, 200, 40, 255), "w": (255, 240, 150, 255), "r": (255, 140, 30, 255),
           "s": (205, 222, 220, 255), "g": (143, 164, 172, 255)}
# The colours of the pack's own axe: outline, four steels, three woods.
TOOL_COLOURS = {".": (0, 0, 0, 0), "o": (46, 28, 44, 255), "W": (255, 255, 255, 255), "L": (191, 221, 209, 255), "M": (149, 173, 180, 255),
                "D": (134, 113, 140, 255), "f": (255, 145, 72, 255), "h": (232, 104, 56, 255), "g": (182, 67, 54, 255)}
# Each tool is drawn without its outline, which goes round it afterwards.
HOE = """
................
................
.........ff.....
........fhMW....
.......fhgMLW...
......fhg.MMLW..
.....fhg..DMMLW.
....fhg....DMMW.
...fhg......DM..
..fhg...........
.fhg............
.hg.............
................
................
................
................
"""
SCYTHE = """
................
....WWWWWWWMf...
..WWLLLLLMMfg...
.WLLMD....fg....
.WLD.....fg.....
.WD.....fg......
.LD....fg.......
.D....fg........
.....fg.........
....fg..........
...fg...........
..fg............
.fg.............
.g..............
................
................
"""
PICKAXE = """
................
.....WWWWW......
...WWLLLLLWWf...
.....DDDMLLfhg..
.........MfhLW..
.........fhgLW..
........fhgMLLW.
.......fhg.DMLW.
......fhg...DLW.
.....fhg....DLW.
....fhg.....DLW.
...fhg.......LW.
..fhg........W..
.fhg.........W..
.hg.............
................
"""
SUN = """
.......oo.......
..oo..oyyo..oo..
.oyyo.oyyo.oyyo.
.oyyyooooooyyyo.
..oyoyyyyyyoyo..
...oyywwyyyyo...
.oooywwyyyyyooo.
oyyoywyyyyyroyyo
oyyoyyyyyyyroyyo
.oooyyyyyyrrooo.
...oyyyyyrrro...
..oyoyyrrrroyo..
.oyyyooooooyyyo.
.oyyo.oyyo.oyyo.
..oo..oyyo..oo..
.......oo.......
"""
MOON = """
................
.....ooooo......
...oosssgo......
..ossssgo.......
..osssgo........
.ossssgo........
.osssgo.........
.osssgo.........
.osssgo.......o.
.ossssgo.....oo.
.osssssgooooogo.
..ossssssssssgo.
..ogssssssssgo..
...ogggssgggo...
....oogggggo....
......ooooo.....
"""


def cell(sheet, at):
    row, column = at
    return sheet.crop((column * 16, row * 16, column * 16 + 16, row * 16 + 16))


def drawn(rows, colours=COLOURS):
    image = Image.new("RGBA", (16, 16))
    for y, row in enumerate(rows.split()):
        assert len(row) == 16, (y, row)
        for x, letter in enumerate(row):
            image.putpixel((x, y), colours[letter])
    return image


def outlined(rows):
    rows = rows.split()
    full = lambda x, y: 0 <= x < 16 and 0 <= y < 16 and rows[y][x] != "."
    return "\n".join("".join("o" if rows[y][x] == "." and (full(x - 1, y) or full(x + 1, y) or full(x, y - 1) or full(x, y + 1)) else rows[y][x]
                             for x in range(16)) for y in range(16))


def grown(image, by):
    return image.resize((image.width * by, image.height * by), Image.NEAREST)


def main():
    sheet = Image.open(SHEET).convert("RGBA")
    icons = {name: grown(cell(sheet, at), BIG) for name, at in PICKS.items()}
    icons |= {name: grown(Image.open(SEA / f"{at}.png").convert("RGBA"), BIG) for name, at in SEA_PICKS.items()}
    for crop in SEEDS:
        icon = Image.new("RGBA", (16 * BIG, 16 * BIG))
        icon.alpha_composite(grown(cell(sheet, POUCH), BIG))
        label = grown(cell(sheet, PICKS[crop]), 2)
        icon.alpha_composite(label, (16 * BIG - label.width, 16 * BIG - label.height))
        icons[crop + "_seed"] = icon
    icons |= {name: grown(drawn(outlined(rows), TOOL_COLOURS), BIG) for name, rows in (("hoe", HOE), ("scythe", SCYTHE), ("pickaxe", PICKAXE))}
    icons["sun"], icons["moon"] = grown(drawn(SUN), BIG), grown(drawn(MOON), BIG)
    OUT.mkdir(parents=True, exist_ok=True)
    for name, icon in icons.items():
        icon.save(OUT / f"{name}.png")


main()
