"""A thin warm edge on the hand and forearm the Stranger holds out, as from the lamp behind. The rest stays dark.
Run it again after `install_cast.py stranger`, which writes `offer` without it. Running it twice changes nothing.

    python tools/art/story_sets/hand_edge.py

No lamp lights the Stranger (`Outlines` in RoomSet.cs), so the two colours are in `UnlitColours` of the sprite and shine as painted."""
import re
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parents[3] / "assets/sprites/npcs/stranger"
CLOAK = {(0x27, 0x29, 0x2E), (0x1A, 0x1B, 0x1F), (0x0F, 0x10, 0x13)}
EDGE, SOFT = (0xD8, 0x8C, 0x48), (0x7E, 0x4A, 0x28)      # the open hand, the forearm over the cloak
LEFT, TOP, BOTTOM = 58, 57, 72                            # where the arm is in a frame

for path in sorted(HERE.glob("offer_*.png")):
    if path.stem.endswith("_n"):
        continue
    img = Image.open(path).convert("RGBA")
    px, was = img.load(), img.copy().load()
    skin = lambda x, y: was[x, y][3] > 0 and was[x, y][:3] not in CLOAK
    done = 0
    for x in range(LEFT, img.width):
        for y in range(TOP, BOTTOM):
            if not skin(x, y) or skin(x, y - 1):
                continue
            px[x, y] = (EDGE if was[x, y - 1][3] == 0 else SOFT) + (255,)
            done += 1
    if any(px[x, y][:3] == EDGE for x in range(LEFT, img.width) for y in range(TOP, BOTTOM)):
        img.save(path)
    print(path.name, done)

sprite = HERE / "sprite.tres"
text = sprite.read_text(encoding="utf-8")
colours = re.search(r"UnlitColours = PackedColorArray\((.*?)\)", text)
values = colours.group(1)
for c in (EDGE, SOFT):
    entry = ", ".join(f"{v / 255:.6g}" for v in c) + ", 1"
    if entry not in values:
        values += ", " + entry
sprite.write_text(text.replace(colours.group(1), values), encoding="utf-8", newline="\n")
