"""Combine rendered combat range captures without changing their colours."""
import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageOps

parser = argparse.ArgumentParser()
parser.add_argument("captures", type=Path)
parser.add_argument("--rank1", action="store_true")
args = parser.parse_args()
spells = ["ignition", "electric-arc", "force-barrage", "grease", "heal", "shield", "guidance", "fear",
          "frostbite", "caustic-blast", "divine-lance", "void-warp", "slashing-gust", "tangle-vine", "spout", "scatter-scree", "haunting-hymn"]
if args.rank1:
    spells = ["breathe-fire", "thunderstrike", "force-barrage", "chilling-spray", "acidic-burst",
              "concordant-choir", "grim-tendrils", "sacred-beasts", "briny-bolt", "hydraulic-push",
              "runic-weapon", "mystic-armor", "sure-strike", "bless", "bane", "heal", "harm", "soothe",
              "fear", "grease", "gust-of-wind", "wooden-fists", "signal-skyrocket", "spirit-link", "kinetic-ram"]
columns = 5 if args.rank1 else 4
for close in [False, True]:
    tile = (360, 270 if close else 203) if args.rank1 else (400, 300 if close else 225)
    rows = (len(spells) + columns - 1) // columns
    sheet = Image.new("RGB", (tile[0] * columns, (tile[1] + 30) * rows), (24, 26, 34))
    draw = ImageDraw.Draw(sheet)
    for index, spell in enumerate(spells):
        time = "0.40" if spell in ["grease", "heal", "shield", "guidance", "fear", "tangle-vine", "spout"] else "0.12"
        if args.rank1 and spell in ["runic-weapon", "mystic-armor", "sure-strike", "bless", "bane", "soothe", "spirit-link", "wooden-fists"]:
            time = "0.40"
        if not (args.captures / f"{spell}-{time}.png").exists():
            continue
        frame = Image.open(args.captures / f"{spell}-{time}.png").convert("RGB")
        if close:
            frame = frame.crop((470, 170, 1190, 710))
        frame = ImageOps.contain(frame, tile)
        x, y = index % columns * tile[0], index // columns * (tile[1] + 30)
        draw.text((x + 8, y + 8), spell, fill="white")
        sheet.paste(frame, (x, y + 30))
    prefix = "rank1-" if args.rank1 else ""
    sheet.save(args.captures / (prefix + ("close-sheet.png" if close else "game-sheet.png")))
