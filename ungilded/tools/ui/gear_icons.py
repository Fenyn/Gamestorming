"""Icons of found gear that has no picture of its own, one for each weapon group, and of the potion, the key and leather. Cropped from Clockwork
Raven's "Icons Premium" sheet (bought, F:/UnityNVME/Art/Sprites/Raven Megapack), drawn three times as large. Entries go into item_icons.tres as
"group:<weapon group>" and into farm_icons.tres by item id.
  python tools/ui/gear_icons.py"""
from pathlib import Path
from PIL import Image

SHEET = Path("F:/UnityNVME/Art/Sprites/Raven Megapack/Icons Premium/Full Spritesheet/16x16.png")
ICONS = Path(__file__).resolve().parents[2] / "assets/icons"
BIG = 3
PICKS = {"homestead": {"healing_potion": (94, 9), "crypt_gate_key": (13, 6), "leather": (30, 11)},
         "equipment": {"group-bow": (280, 10), "group-crossbow": (280, 8), "group-spear": (279, 4), "group-polearm": (279, 1), "group-hammer": (280, 4),
                       "group-flail": (280, 2), "group-club": (281, 0), "group-sling": (280, 12), "group-dart": (278, 3), "group-brawling": (280, 15),
                       "group-pick": (279, 0)}}

if __name__ == "__main__":
    sheet = Image.open(SHEET).convert("RGBA")
    for folder, picks in PICKS.items():
        for name, (row, column) in picks.items():
            icon = sheet.crop((column * 16, row * 16, column * 16 + 16, row * 16 + 16))
            icon.resize((16 * BIG, 16 * BIG), Image.NEAREST).save(ICONS / folder / f"{name}.png")
